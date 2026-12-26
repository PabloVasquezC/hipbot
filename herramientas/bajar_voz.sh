#!/usr/bin/env bash
# Baja el modelo de voz que usa api/voz.py (Kokoro-82M, Apache 2.0).
set -euo pipefail

cd "$(dirname "$0")/.."
mkdir -p api/_modelo
cd api/_modelo

ORIGEN=https://huggingface.co/onnx-community/Kokoro-82M-v1.0-ONNX/resolve/main
curl -fsSL --retry 3 --remote-name-all \
  "$ORIGEN/onnx/model_quantized.onnx" \
  "$ORIGEN/voices/ef_dora.bin" "$ORIGEN/voices/em_alex.bin" "$ORIGEN/voices/em_santa.bin"

sha256sum --check --quiet <<'SUMAS'
fbae9257e1e05ffc727e951ef9b9c98418e6d79f1c9b6b13bd59f5c9028a1478  model_quantized.onnx
f66ec66bd295acb18372e37008533a9a3228483ccd294e7538d5d9294ac9a532  ef_dora.bin
27809e9eafdcbcfff90a3016c697568676531de2a2c39cee29c96c7bd6b83e95  em_alex.bin
ad43b774e1ca24d05c6161297d8aeb770ac3d29bb95daf516727af5f7d543683  em_santa.bin
SUMAS
