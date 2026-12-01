<#
.SYNOPSIS
  Builds delivery\cda-kubeadm.ova on Windows.

.DESCRIPTION
  1. Builds and saves the two generated images into build\images\ (Git-ignored).
  2. Stops Docker Desktop / WSL2 so VirtualBox does not fall back to Hyper-V.
  3. Recreates the temporary Vagrant VM and provisions the kubeadm cluster.
  4. Verifies the app, powers off the VM cleanly, exports the OVA.
  5. Removes the build VM and optionally smoke-tests delivery\start.bat.

  Run from a Windows-visible path (C:\..., E:\..., or WSL /mnt/e/...).
  Do NOT keep the repo inside the WSL ext4 filesystem: Windows Vagrant must
  be able to read build\images\*.tar.

.EXAMPLE
  .\build-windows.ps1

.EXAMPLE
  .\build-windows.ps1 -NoTest   # skip the final start.bat smoke test
#>
[CmdletBinding()]
param(
  [switch]$NoTest,
  [string]$Box = 'ubuntu/jammy64'
)

$ErrorActionPreference = 'Stop'

$Root      = Split-Path -Parent $MyInvocation.MyCommand.Path
$BuildDir  = Join-Path $Root 'build'
$ImagesDir = Join-Path $BuildDir 'images'
$AppDir    = Join-Path $Root 'demo-bundle\app'
$Delivery  = Join-Path $Root 'delivery'
$OVA       = Join-Path $Delivery 'cda-kubeadm.ova'
$VM        = 'CDA-Kubeadm-VM'

function Say($message) {
  Write-Host "`n==> $message" -ForegroundColor Cyan
}

function Check($exitCode, $what) {
  if ($exitCode -ne 0) {
    throw "$what failed with exit code $exitCode"
  }
}

# ---------------------------------------------------------------- preflight
if ($Root -match '^\\\\wsl(\.localhost)?\\') {
  Write-Warning 'The repo is inside the WSL filesystem. Move it to a Windows path or Vagrant may not see build\images\*.tar.'
}

$Vagrant = if (Test-Path 'C:\Program Files\Vagrant\bin\vagrant.exe') {
  'C:\Program Files\Vagrant\bin\vagrant.exe'
} else {
  'vagrant'
}

$VBox = if (Test-Path 'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe') {
  'C:\Program Files\Oracle\VirtualBox\VBoxManage.exe'
} else {
  'VBoxManage.exe'
}

foreach ($tool in @('docker', $Vagrant, $VBox)) {
  if (-not (Get-Command $tool -ErrorAction SilentlyContinue) -and -not (Test-Path $tool)) {
    throw "Missing tool: $tool"
  }
}

Say 'Checking Vagrant box'
$boxes = & $Vagrant box list 2>$null
if (-not ($boxes | Select-String -SimpleMatch $Box)) {
  Say "Adding box $Box (one-time download)"
  & $Vagrant box add $Box
  Check $LASTEXITCODE 'vagrant box add'
}

# ------------------------------------------------------------- docker images
Say 'Ensuring Docker Desktop is running'
& docker info --format '{{.ServerVersion}}' 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
  $dockerDesktop = 'C:\Program Files\Docker\Docker\Docker Desktop.exe'
  if (-not (Test-Path $dockerDesktop)) {
    throw 'Docker Desktop is not running and could not be found.'
  }
  Start-Process $dockerDesktop
  $ready = $false
  for ($i = 0; $i -lt 60; $i++) {
    Start-Sleep -Seconds 3
    & docker info --format '{{.ServerVersion}}' 2>$null | Out-Null
    if ($LASTEXITCODE -eq 0) { $ready = $true; break }
  }
  if (-not $ready) { throw 'Docker Desktop did not become ready.' }
}

New-Item -ItemType Directory -Force -Path $ImagesDir | Out-Null

Say 'Building cda-kubeadm-node:latest'
& docker build -f (Join-Path $BuildDir 'kubeadm-node.Dockerfile') `
  --build-arg K8S_MINOR=1.31 -t cda-kubeadm-node:latest $BuildDir
Check $LASTEXITCODE 'docker build (kubeadm node)'

& docker save -o (Join-Path $ImagesDir 'kubeadm-node.tar') cda-kubeadm-node:latest
Check $LASTEXITCODE 'docker save (kubeadm node)'

Say 'Building cda-demo:latest'
& docker build -t cda-demo:latest $AppDir
Check $LASTEXITCODE 'docker build (demo app)'

& docker save -o (Join-Path $ImagesDir 'cda-demo.tar') cda-demo:latest
Check $LASTEXITCODE 'docker save (demo app)'

# --------------------------------------------------- avoid Hyper-V slowdown
Say 'Stopping Docker Desktop and WSL2'
Get-Process 'Docker Desktop', 'com.docker.backend' -ErrorAction SilentlyContinue |
  Stop-Process -Force -ErrorAction SilentlyContinue
& wsl --shutdown 2>$null
Start-Sleep -Seconds 5
Get-Process vmmemWSL -ErrorAction SilentlyContinue |
  Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

# ------------------------------------------------------------- build the VM
Push-Location $BuildDir
try {
  Say 'Removing any previous build VM'
  & $Vagrant destroy -f 2>&1 | Out-Null

  Say 'Creating and provisioning the VM (this takes a while)'
  & $Vagrant up
  Check $LASTEXITCODE 'vagrant up'

  Say 'Verifying the cluster'
  & $Vagrant ssh -c 'curl -s http://127.0.0.1:30080/healthz; echo; k get nodes'
  Check $LASTEXITCODE 'vagrant ssh verification'

  Say 'Powering off cleanly'
  & $Vagrant ssh -c 'sudo poweroff' 2>&1 | Out-Null

  # systemd must stop Docker and the three kubeadm node containers, which can
  # take ~10 minutes on a busy Windows host. Give it a generous window.
  $poweredOff = $false
  $deadline = (Get-Date).AddMinutes(15)
  while ((Get-Date) -lt $deadline) {
    $state = & $VBox showvminfo $VM --machinereadable 2>$null |
      Select-String 'VMState="poweroff"'
    if ($state) { $poweredOff = $true; break }
    Start-Sleep -Seconds 3
  }
  if (-not $poweredOff) {
    throw 'VM did not power off cleanly. Do not export a running VM.'
  }
} finally {
  Pop-Location
}

# -------------------------------------------------------------- export a OVA
Say 'Exporting the OVA'
Remove-Item $OVA -Force -ErrorAction SilentlyContinue
& $VBox export $VM -o $OVA --ovf20
Check $LASTEXITCODE 'VBoxManage export'

Say 'Removing the build VM'
& $VBox unregistervm $VM --delete 2>&1 | Out-Null

# ------------------------------------------------------------ smoke test
if (-not $NoTest) {
  Say 'Smoke-testing delivery\start.bat --headless'
  $startBat = Join-Path $Delivery 'start.bat'
  & cmd /c "`"$startBat`" --headless"
  Check $LASTEXITCODE 'start.bat smoke test'
}

$item = Get-Item $OVA
$sizeGb = [math]::Round($item.Length / 1GB, 2)
Write-Host "`nDONE: $($item.FullName) ($sizeGb GB)"
