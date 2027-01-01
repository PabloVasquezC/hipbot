#!/usr/bin/env bash
# Compila la versión web en Vercel, que no trae Flutter instalado.
set -euo pipefail

VERSION=3.50.4
SDK="${TMPDIR:-/tmp}/flutter-$VERSION"

if [ ! -x "$SDK/bin/flutter" ]; then
  git clone --quiet --depth 1 --branch "$VERSION" https://github.com/flutter/flutter.git "$SDK"
fi
export PATH="$SDK/bin:$PATH"

flutter --disable-analytics
herramientas/bajar_oido.sh
flutter build web --release --no-web-resources-cdn
