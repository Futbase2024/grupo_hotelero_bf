#!/bin/bash

# BF Stay - Build Web para Producción
# Uso: ./scripts/build_web.sh [--quiet]

set -e

QUIET=false
if [[ "$1" == "--quiet" ]]; then
    QUIET=true
fi

# Configuración versionada (URL de Supabase, anon key y ENVIRONMENT=prod)
CONFIG_FILE="config/prod.json"
if [ ! -f "$CONFIG_FILE" ]; then
    echo "❌ Falta $CONFIG_FILE (ejecuta el script desde la raíz del repo)"
    exit 1
fi
SUPABASE_URL=$(python3 -c "import json,sys; print(json.load(open(sys.argv[1]))['SUPABASE_URL'])" "$CONFIG_FILE")

# Dominio de producción
DOMAIN="https://bf-stay.pages.dev"

if [ "$QUIET" = false ]; then
    echo "🚀 Iniciando build web para BF Stay..."
    echo ""
    echo "📦 Compilando Flutter Web..."
    echo "   URL: $SUPABASE_URL"
    echo "   Dominio: $DOMAIN"
    echo ""
fi

# Siempre con el Flutter del proyecto (FVM, .fvmrc): en un script de bash no
# existe el alias flutter → fvm flutter y se usaría otro Flutter del PATH.
fvm flutter build web --release \
  --dart-define-from-file="$CONFIG_FILE" \
  --no-tree-shake-icons \
  --no-wasm-dry-run

if [ "$QUIET" = false ]; then
    echo ""
    echo "✅ Build completado!"
    echo ""
    echo "📁 Output: build/web/"
    echo "🌐 Sube esta carpeta a Cloudflare Pages"
    echo ""
    echo "🔗 Recuerda configurar en Supabase:"
    echo "   - Site URL: $DOMAIN"
    echo "   - Redirect URLs: $DOMAIN/**"
fi
