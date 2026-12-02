$ErrorActionPreference = "Stop"

$dir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Parent $MyInvocation.MyCommand.Path }
Set-Location -LiteralPath $dir

$tex = "presentacion.tex"

if (-not (Test-Path -LiteralPath $tex)) {
    Write-Host "No se encuentra $tex en $dir" -ForegroundColor Red
    exit 1
}

if (-not (Get-Command xelatex -ErrorAction SilentlyContinue)) {
    Write-Host "No se encuentra xelatex. Instala MiKTeX o TeX Live y anade xelatex al PATH." -ForegroundColor Red
    exit 1
}

Write-Host "Compilando $tex (2 pasadas)..." -ForegroundColor Cyan

for ($i = 1; $i -le 2; $i++) {
    Write-Host "  Pasada $i de 2" -ForegroundColor DarkGray
    & xelatex -interaction=nonstopmode -halt-on-error $tex
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Error en la pasada $i. Revisa presentacion.log." -ForegroundColor Red
        exit $LASTEXITCODE
    }
}

Write-Host "Listo: presentacion.pdf" -ForegroundColor Green
