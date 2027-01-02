#!/usr/bin/env bash
# Compila la web: la portada (React) en la raíz y la app (Flutter) en /app/.
# Corre en Vercel, que trae Node pero no Flutter.
set -euo pipefail

cd "$(dirname "$0")/.."

VERSION=3.50.4
SDK="${TMPDIR:-/tmp}/flutter-$VERSION"

if [ ! -x "$SDK/bin/flutter" ]; then
  git clone --quiet --depth 1 --branch "$VERSION" https://github.com/flutter/flutter.git "$SDK"
fi
export PATH="$SDK/bin:$PATH"

flutter --disable-analytics
herramientas/bajar_oido.sh
flutter build web --release --no-web-resources-cdn --base-href /app/ --output build/app

# La portada usa el mismo cerebro y los mismos textos que la app.
dart run herramientas/contenido_portada.dart
dart compile js -O4 --no-source-maps -o portada/public/cerebro.js lib/cerebro/para_la_web.dart
rm -f portada/public/cerebro.js.deps
(cd portada && npm ci --no-audit --no-fund && npm run build)

rm -rf build/web
cp -r portada/dist build/web
mv build/app build/web/app
