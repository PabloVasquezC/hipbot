#!/usr/bin/env bash
# Baja la biblioteca con que web/oido.js transcribe canciones en el navegador:
# transformers.js (Apache 2.0), que trae ONNX Runtime (MIT).
set -euo pipefail

cd "$(dirname "$0")/.."
VERSION=4.4.0
ORT=1.31.1
NPM=https://registry.npmjs.org
DESTINO=web/oido
mkdir -p "$DESTINO"

bajar() { # paquete archivo versión rutas…
  local url="$NPM/$1/-/$2-$3.tgz"
  curl -fsSL --retry 3 "$url" | tar -xz -C "$DESTINO" --strip-components=2 "${@:4}"
}
bajar @huggingface/transformers transformers "$VERSION" package/dist/transformers.min.js
bajar onnxruntime-web onnxruntime-web "$ORT" \
  package/dist/ort-wasm-simd-threaded.asyncify.mjs \
  package/dist/ort-wasm-simd-threaded.asyncify.wasm

cd "$DESTINO"
sha256sum --check --quiet <<'SUMAS'
59cf781530e1a16df2a291d78798e3ec1152467edaec402d6f9599d85047c302  ort-wasm-simd-threaded.asyncify.mjs
ca319e9539cd0f1e291cf56074760121eaf39650f5dbf84b6e52c07f4b2944ec  ort-wasm-simd-threaded.asyncify.wasm
18d9d80795bc14f6ff6e31809c83213a3b851d61b59a259ffa4e1de835729f56  transformers.min.js
SUMAS
