---
name: graphify
description: "Arma y consulta un grafo del código de hipbot con Graphify. Usar cuando el usuario escriba /graphify o pida el grafo o mapa del código."
---

# /graphify en hipbot

Versión corta para no gastar tokens. El skill oficial de `graphifyy` 0.9.139 está completo en `references/skill-oficial.md` (unos 13.000 tokens): ábrelo solo si piden algo que no está aquí, como exportar a otros formatos o incluir documentos e imágenes.

Primero, desde la raíz del repositorio:

```bash
cd "$(git rev-parse --show-toplevel 2>/dev/null || echo hipbot)"
export PATH="$HOME/.local/bin:$PATH"
command -v graphify >/dev/null || uv tool install -q graphifyy==0.9.139 || pip install -q graphifyy==0.9.139
graphify update .
```

Instala la herramienta si falta y arma el grafo en segundos, sin usar el modelo.

- `/graphify` o `/graphify .`: resume en español lo principal de `graphify-out/GRAPH_REPORT.md` y entrega `graphify-out/graph.html`. No pegues el informe ni lances subagentes.
- `/graphify query "..."`, `explain "X"`, `path "A" "B"`: corre `graphify` con esos argumentos. La búsqueda es por palabras: usa nombres del código, no la pregunta tal cual.
- `graphify outline ARCHIVO` y `graphify def NOMBRE`: líneas exactas, mucho más baratas que leer el archivo entero.

Límites con Dart, comprobados en este repositorio:

- Casi no hay llamadas entre funciones en el grafo. `callers` las completa con una búsqueda de texto; `callees`, `chain` y `path` pueden no encontrar nada.
- `importers` omite los archivos de otras carpetas (da 10 de los 27 que importan `fonetica.dart`). Para eso usa `grep -rl "fonetica.dart'" lib test`.

`.graphifyignore` deja fuera imágenes y documentos, que gastarían tokens. `graphify-out/` no se sube al repositorio.
