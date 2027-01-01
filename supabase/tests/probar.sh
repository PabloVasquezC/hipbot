#!/usr/bin/env bash
# Prueba las reglas de la comunidad en una base desechable. Necesita un Postgres
# 15 o más nuevo encendido, y un usuario que pueda crear bases y roles.
set -euo pipefail
cd "$(dirname "$0")/.."

BASE=hipbot_prueba
dropdb --if-exists "$BASE" 2>/dev/null
trap 'dropdb "$BASE"' EXIT
createdb "$BASE"
psql -qX -v ON_ERROR_STOP=1 -o /dev/null -d "$BASE" \
  -f tests/apoyo.sql $(printf -- '-f %s ' migrations/*.sql) -f tests/comunidad.sql
