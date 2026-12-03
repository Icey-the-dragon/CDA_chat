# Memoria del proyecto CDA — fuente LaTeX

Archivos incluidos:

| Archivo | Qué es |
|---|---|
| `MEMORIA DEL PROYECTO CDA.pdf` | PDF original exportado de Slides. |
| `presentacion.tex` | Fuente LaTeX editable de las 23 diapositivas. |
| `presentacion.pdf` | PDF generado desde `presentacion.tex`. |
| `capturas/` | Capturas reales del arranque, el panel y las pruebas del clúster. |
| `compilar.ps1` | Script que compila la presentación con XeLaTeX. |
| `LEEME.md` | Este documento. |

## Cómo compilar

Requisitos: **MiKTeX** o **TeX Live** con `xelatex` instalado.

Abre PowerShell en esta carpeta y ejecuta:

```powershell
.\compilar.ps1
```

También puedes compilar a mano. Hacen falta **dos pasadas** porque las diapositivas usan `remember picture`:

```powershell
xelatex -interaction=nonstopmode presentacion.tex
xelatex -interaction=nonstopmode presentacion.tex
```

O, si tienes `latexmk`:

```powershell
latexmk -xelatex presentacion.tex
```

## Cómo editar

Cada diapositiva empieza en un comentario como:

```latex
% ======================= Diapositiva 6 =======================
```

El texto está dentro de un `\node`. Por ejemplo:

```latex
\node[...] at ($(O)+(174.75,318.90)$)
  {{\spaceskip=0.5498em\relax \textcolor[HTML]{1C1E1A}{Node.js 22 ...}}};
```

Para cambiar el contenido, edita solo las palabras que hay dentro del `\textcolor`.
No borres el grupo `{{\spaceskip=0.5498em\relax ...}}`: mantiene el ancho de los
espacios del diseño original, que es monoespaciado.

### Coordenadas y tamaño

- Cada página mide **960 × 540 bp** (16:9).
- El dibujo usa las coordenadas originales de Slides: **1280 × 720 px**.
- `x` crece hacia la derecha e `y` hacia abajo.
- La esquina superior izquierda de la página es `(0,0)`.
- `1 px = 0.75 bp`.

### Retoques habituales

- **Cambiar un texto:** edita las palabras dentro del `\textcolor` de su `\node`.
- **Mover una caja:** cambia el `(x,y)` que aparece tras `$(O)+`.
- **Cambiar el ancho:** modifica `text width=...`.
- **Cambiar el tamaño de letra:** modifica los dos valores de `\fontsize{...}{...}`.
- **Forzar un salto de línea:** escribe `\\` dentro del texto.
- **Añadir una caja nueva:** copia un `\node` completo y ajusta posición, ancho y texto.
- **Cambiar un color:** los colores están definidos al principio con `\definecolor`.

### Caracteres especiales

En LaTeX hay que escapar algunos caracteres:

| Carácter | Cómo escribirlo |
|---|---|
| `_` | `\_` |
| `&` | `\&` |
| `%` | `\%` |
| `#` | `\#` |
| `$` | `\$` |
| `{` `}` | `\{` `\}` |
| `\` | `\textbackslash{}` |
| `~` | `\textasciitilde{}` |
| `^` | `\textasciicircum{}` |

### Tipografía

Se usa **Consolas**. Si no está instalada, el fuente prueba Menlo, DejaVu Sans
Mono y Latin Modern Mono, en ese orden. Para usar otra fuente, cambia la línea:

```latex
\newfontfamily\monofont{Consolas}[BoldFont={Consolas Bold}]
```

## Notas sobre la fidelidad

- El PDF original tiene las **sombras de los títulos rasterizadas**; esta versión
  dibuja esos títulos como texto vectorial, así que se ven más nítidos y pueden
  diferir ligeramente al hacer mucho zoom.
- Los saltos de línea de los párrafos pueden variar en una palabra respecto al
  PDF original, porque Chrome y TeX reparten las líneas con algoritmos distintos.
  El contenido y la maqueta son los mismos.
- El PDF original sigue disponible por separado; `presentacion.pdf` es la versión
  regenerable desde LaTeX.

## Estructura de la presentación

1. Portada
2. Índice
3. Entorno
4. Herramientas
5. Tecnologías
6. Aplicación de demostración
7. `kube-flannel.yml`
8. `metrics-server.yaml`
9. `demo.yaml`
10. Proceso (pasos 1–4)
11–14. Demostración (comprobaciones 1–4)
15. Conclusiones
16. Arranque con `start.bat`
17. Panel web en `127.0.0.1:8080`
18. Nodos `Ready`
19. Balanceo con el Service `demo`
20. Autoescalado con el HPA
21. Self-healing del Deployment
22. La web sigue con el master caído
23. Acceso SSH a la VM
