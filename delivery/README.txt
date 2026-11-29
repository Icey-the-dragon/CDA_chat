CDA - Kubernetes con kubeadm (una VM)

Requisito: VirtualBox 7 en Windows. Nada mas.

1) Copia esta carpeta al PC del profesor.
2) Ejecuta start.bat (Windows) o start.sh (Linux: ./start.sh).
3) Espera 3-6 minutos (según lo rápido que arranque VirtualBox en tu PC).
   Se abre la VM y el navegador en la URL que indica la ventana
   (normalmente http://127.0.0.1:8080/).

Opcion: para dejar la VM en segundo plano (sin ventana), anade --headless:
   start.bat --headless     (Windows)
   ./start.sh --headless    (Linux)
Tambien funciona definiendo la variable HEADLESS=1. El navegador se abre igual.

Dentro ya esta todo instalado y configurado: swap desactivada, Flannel,
cluster kubeadm con 1 master + 2 workers, la aplicacion y el HPA.
No hace falta Internet ni Docker en el host.

Dentro de la VM: usuario vagrant, contrasena vagrant. Puedes entrar por SSH
desde el host con "ssh vagrant@localhost -p 2222" y esa contrasena, o abrir
la ventana de la VM (start.bat sin --headless) e iniciar sesion alli.
El atajo "k" equivale a "sudo docker exec cda-master kubectl".

La propia web incluye una terminal: escribe un comando y pulsa Ejecutar o
Enter. Los comandos se ejecutan con bash dentro de cda-master. Tambien esta
el atajo "k", asi que "k get pods" o "k scale deployment/demo --replicas=4"
funcionan igual que en la VM.

Cuatro comprobaciones (desde una terminal de la VM o desde la web):
Con nombre de usuario y contraseña "vagrant"

1) Balanceo: abre la web y pulsa "Pedir otra"; el pod cambia.
   Desde la terminal de la web: bench-run
   Desde la VM: bench-run (o sudo docker exec cda-master bench-run)

2) Escalado manual y automatico:
   k scale deployment/demo --replicas=4
   k apply -f /opt/cda/load.yaml

3) Fallo de un pod:
   k delete pod "$(k get pods -l app=demo -o jsonpath='{.items[0].metadata.name}')"
   k get pods -l app=demo -w

4) Fallo del master:
   sudo docker stop cda-master
   sudo docker start cda-master
   La web sigue respondiendo porque el Service esta en los workers.

Para apagar: cierra la ventana de la VM o ejecuta:
"C:\Program Files\Oracle\VirtualBox\VBoxManage.exe" controlvm CDA-Kubeadm-VM poweroff
