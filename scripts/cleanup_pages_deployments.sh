#!/bin/bash
# BF Stay - Borrar despliegues antiguos de Cloudflare Pages
#
# Lista todos los despliegues del proyecto y borra todos MENOS el actual de
# producción (canonical_deployment). Cada despliegue antiguo sigue accesible en
# su propia URL (<hash>.bf-stay.pages.dev), por eso se borran.
#
# Uso:
#   export CLOUDFLARE_API_TOKEN=...      # token temporal con "Cloudflare Pages: Edit"
#   export CLOUDFLARE_ACCOUNT_ID=...     # cuenta donde está el proyecto bf-stay
#   ./scripts/cleanup_pages_deployments.sh [proyecto]   # por defecto: bf-stay
#
# Primero muestra la lista y pide escribir BORRAR para continuar.
# Requiere curl y jq.

set -euo pipefail

PROJECT="${1:-bf-stay}"
API="https://api.cloudflare.com/client/v4"

: "${CLOUDFLARE_API_TOKEN:?Falta CLOUDFLARE_API_TOKEN}"
: "${CLOUDFLARE_ACCOUNT_ID:?Falta CLOUDFLARE_ACCOUNT_ID}"
command -v jq >/dev/null || { echo "❌ Falta jq"; exit 1; }

BASE="$API/accounts/$CLOUDFLARE_ACCOUNT_ID/pages/projects/$PROJECT"

cf() { # cf METHOD URL -> JSON; sale si la API devuelve error
  local out
  out=$(curl -sS -X "$1" "$2" -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN")
  if [ "$(jq -r '.success' <<<"$out")" != "true" ]; then
    echo "❌ Error de la API en $1 $2:" >&2
    jq -r '.errors[]? | "   [\(.code)] \(.message)"' <<<"$out" >&2
    return 1
  fi
  printf '%s' "$out"
}

echo "🔎 Proyecto: $PROJECT"

# Despliegue actual de producción: este NO se borra nunca.
PROJECT_JSON=$(cf GET "$BASE")
KEEP_ID=$(jq -r '.result.canonical_deployment.id // empty' <<<"$PROJECT_JSON")
if [ -z "$KEEP_ID" ]; then
  echo "❌ No se encontró el despliegue actual de producción. No se borra nada."
  exit 1
fi
KEEP_URL=$(jq -r '.result.canonical_deployment.url // ""' <<<"$PROJECT_JSON")

# Se recogen TODAS las páginas antes de borrar (borrar mientras se pagina
# desplazaría las páginas y se saltarían despliegues).
ALL="[]"
PAGE=1
while :; do
  RESP=$(cf GET "$BASE/deployments?page=$PAGE&per_page=25")
  ALL=$(jq -s '.[0] + .[1].result' <(echo "$ALL") <(echo "$RESP"))
  TOTAL_PAGES=$(jq -r '.result_info.total_pages // 1' <<<"$RESP")
  [ "$PAGE" -ge "$TOTAL_PAGES" ] && break
  PAGE=$((PAGE + 1))
done

TOTAL=$(jq 'length' <<<"$ALL")
TO_DELETE=$(jq -r --arg keep "$KEEP_ID" '[.[] | select(.id != $keep)]' <<<"$ALL")
N_DELETE=$(jq 'length' <<<"$TO_DELETE")

echo ""
echo "✅ SE CONSERVA (producción actual): $KEEP_ID  $KEEP_URL"
echo ""
echo "Despliegues encontrados: $TOTAL · a borrar: $N_DELETE"
echo ""
printf '%-3s %-20s %-11s %-22s %-10s %s\n' "" "FECHA (UTC)" "ENTORNO" "RAMA" "ID" "URL"
jq -r --arg keep "$KEEP_ID" '
  sort_by(.created_on) | reverse | .[] |
  [ (if .id == $keep then "✅" else "🗑 " end),
    (.created_on[0:19] | sub("T"; " ")),
    .environment,
    ((.deployment_trigger.metadata.branch // "-")[0:22]),
    .id[0:8],
    .url ] | @tsv' <<<"$ALL" |
  while IFS=$'\t' read -r mark date env branch id url; do
    printf '%-3s %-20s %-11s %-22s %-10s %s\n' "$mark" "$date" "$env" "$branch" "$id" "$url"
  done

if [ "$N_DELETE" -eq 0 ]; then
  echo ""
  echo "Nada que borrar."
  exit 0
fi

echo ""
read -r -p "Escribe BORRAR para eliminar los $N_DELETE despliegues marcados con 🗑 : " ANSWER
if [ "$ANSWER" != "BORRAR" ]; then
  echo "Cancelado. No se ha borrado nada."
  exit 0
fi

OK=0
FAIL=0
for ID in $(jq -r '.[].id' <<<"$TO_DELETE"); do
  # Doble seguro: nunca el de producción actual.
  [ "$ID" = "$KEEP_ID" ] && continue
  # force=true: necesario para despliegues con alias (p. ej. el último de una rama).
  if cf DELETE "$BASE/deployments/$ID?force=true" >/dev/null; then
    echo "🗑  ${ID:0:8} borrado"
    OK=$((OK + 1))
  else
    echo "⚠️  ${ID:0:8} no se pudo borrar"
    FAIL=$((FAIL + 1))
  fi
  sleep 0.3
done

echo ""
echo "Borrados: $OK · fallidos: $FAIL · conservado: ${KEEP_ID:0:8} (producción)"
[ "$FAIL" -eq 0 ] || exit 1
