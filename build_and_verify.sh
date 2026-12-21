#!/bin/bash
#
# BF Stay — compila para tiendas/web y comprueba los binarios.
#
# Uso: ./build_and_verify.sh [--no-build] android|ios|web|all
#
#   --no-build  no compila: solo comprueba los artefactos que ya hay en build/
#               (o en $BFSTAY_BUILD_ROOT, para los tests: scripts/tests/)
#
# Comprueba en cada binario (libapp.so, App.framework/App, main.dart.js):
#   - la marca BFSTAY_BUILD con env=prod, la URL de config/prod.json y debug=false;
#   - que NO aparece la URL directa de Supabase Cloud;
#   - que NO va empaquetado ningún .env;
#   - que la versión coincide con pubspec.yaml;
#   - Android: alineación de 16 KB de las librerías nativas.
# Sale con código ≠ 0 si algo no cuadra. No sube nada a ninguna tienda.

set -euo pipefail
# Ojo: con pipefail no se usa "cmd | grep -q" (SIGPIPE da falsos negativos):
# se guarda la salida y se busca con grep <<<.
cd "$(dirname "$0")"

CONFIG_FILE="config/prod.json"
EXPECTED_URL="https://api-bfstay.axnoria.com"
CLOUD_HOST="qwepisgdqlmqfxwqkztz.supabase.co"
BUILD_ROOT="${BFSTAY_BUILD_ROOT:-build}"
VERIFY_DIR="$BUILD_ROOT/verify"

# ── Argumentos ──────────────────────────────────────────────────────────────
BUILD=true
TARGET=""
for arg in "$@"; do
  case "$arg" in
    --no-build) BUILD=false ;;
    android|ios|web|all) TARGET="$arg" ;;
    *) echo "Uso: $0 [--no-build] android|ios|web|all"; exit 2 ;;
  esac
done
if [ -z "$TARGET" ]; then
  echo "Uso: $0 [--no-build] android|ios|web|all"
  exit 2
fi
if $BUILD && [ "$BUILD_ROOT" != "build" ]; then
  echo "❌ BFSTAY_BUILD_ROOT solo se puede usar con --no-build"
  exit 2
fi
if [ "$TARGET" = "all" ]; then
  PLATFORMS=(android ios web)
else
  PLATFORMS=("$TARGET")
fi

# ── Configuración y versión esperadas ───────────────────────────────────────
if [ ! -f "$CONFIG_FILE" ]; then
  echo "❌ Falta $CONFIG_FILE"
  exit 1
fi
json_value() {
  python3 -I -c "import json,sys; print(json.load(open(sys.argv[1]))[sys.argv[2]])" "$CONFIG_FILE" "$1"
}
CONFIG_URL=$(json_value SUPABASE_URL)
CONFIG_ENV=$(json_value ENVIRONMENT)
if [ "$CONFIG_URL" != "$EXPECTED_URL" ] || [ "$CONFIG_ENV" != "prod" ]; then
  echo "❌ $CONFIG_FILE debe tener SUPABASE_URL=$EXPECTED_URL y ENVIRONMENT=prod"
  echo "   (tiene SUPABASE_URL=$CONFIG_URL, ENVIRONMENT=$CONFIG_ENV)"
  exit 1
fi
MARKER="BFSTAY_BUILD|env=prod|url=$EXPECTED_URL|debug=false"

PUBSPEC_VERSION=$(grep -E '^version:' pubspec.yaml | awk '{print $2}')
VERSION_NAME="${PUBSPEC_VERSION%%+*}"
VERSION_CODE="${PUBSPEC_VERSION##*+}"

echo "📋 Configuración: $CONFIG_FILE → $CONFIG_URL (prod)"
echo "📋 Versión de pubspec: $VERSION_NAME ($VERSION_CODE)"
echo "📋 Plataformas: ${PLATFORMS[*]}$($BUILD || echo ' (sin compilar)')"
echo ""

# ── Utilidades de comprobación ──────────────────────────────────────────────
PLATFORM_FAILS=0
pass() { echo "   ✅ $1"; }
fail() { echo "   ❌ $1"; PLATFORM_FAILS=$((PLATFORM_FAILS + 1)); }

# Comprueba la marca y la ausencia de Cloud en un binario nativo.
check_binary_strings() {
  local label="$1" file="$2"
  local content
  if [ ! -f "$file" ]; then
    fail "$label: no existe $file"
    return
  fi
  content=$(strings -a -n 8 "$file")
  if grep -qF "$MARKER" <<<"$content"; then
    pass "$label: marca de compilación prod/api-bfstay/debug=false"
  else
    local found
    found=$(grep -oE 'BFSTAY_BUILD\|[^ ]*debug=(true|false)' <<<"$content" | head -1 || true)
    fail "$label: falta la marca esperada${found:+ (encontrada: $found)}"
  fi
  if grep -qF "$CLOUD_HOST" <<<"$content"; then
    fail "$label: contiene la URL directa de Supabase Cloud ($CLOUD_HOST)"
  else
    pass "$label: sin URL directa de Supabase Cloud"
  fi
}

check_equal() {
  local label="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    pass "$label: $actual"
  else
    fail "$label: esperado '$expected', encontrado '$actual'"
  fi
}

find_llvm_objdump() {
  if command -v llvm-objdump >/dev/null 2>&1; then
    command -v llvm-objdump
    return
  fi
  local sdk="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}}"
  ls -d "$sdk"/ndk/*/toolchains/llvm/prebuilt/*/bin/llvm-objdump 2>/dev/null | sort -V | tail -1 || true
}

# ── Compilación ─────────────────────────────────────────────────────────────
build_android() {
  echo "📦 Android: AAB (android-arm, android-arm64)..."
  fvm flutter build appbundle \
    --target-platform=android-arm,android-arm64 \
    --release \
    --dart-define-from-file="$CONFIG_FILE"
}

build_ios() {
  echo "📦 iOS: IPA (no se sube)..."
  fvm flutter build ipa \
    --release \
    --dart-define-from-file="$CONFIG_FILE"
}

build_web() {
  echo "📦 Web: scripts/build_web.sh..."
  bash scripts/build_web.sh --quiet
}

# ── Comprobaciones por plataforma ───────────────────────────────────────────
verify_android() {
  local aab="$BUILD_ROOT/app/outputs/bundle/release/app-release.aab"
  local dir="$VERIFY_DIR/android"
  echo "🔍 Android ($aab)"
  if [ ! -f "$aab" ]; then
    fail "no existe $aab"
    return
  fi
  rm -rf "$dir" && mkdir -p "$dir"
  unzip -q "$aab" "base/lib/*" "base/manifest/AndroidManifest.xml" -d "$dir"

  local libapp found_libapp=false
  for libapp in "$dir"/base/lib/*/libapp.so; do
    [ -f "$libapp" ] || continue
    found_libapp=true
    check_binary_strings "libapp.so $(basename "$(dirname "$libapp")")" "$libapp"
  done
  $found_libapp || fail "no hay libapp.so en el AAB"

  local listing
  listing=$(unzip -l "$aab")
  if grep -qE 'flutter_assets/\.env$' <<<"$listing"; then
    fail "el AAB lleva un .env empaquetado"
  else
    pass "sin .env empaquetado"
  fi

  local manifest_version
  manifest_version=$(python3 -I scripts/lib/aab_manifest_version.py "$dir/base/manifest/AndroidManifest.xml")
  check_equal "versionName" "$VERSION_NAME" "${manifest_version% *}"
  check_equal "versionCode" "$VERSION_CODE" "${manifest_version#* }"

  local objdump
  objdump=$(find_llvm_objdump)
  if [ -z "$objdump" ]; then
    fail "no se encuentra llvm-objdump (NDK) para comprobar los 16 KB"
    return
  fi
  local sofile align aligns bad=0 count=0
  while IFS= read -r sofile; do
    count=$((count + 1))
    # Si objdump no puede leerlo no hay segmentos LOAD: eso también es un fallo.
    aligns=$("$objdump" -p "$sofile" 2>/dev/null | awk '/LOAD/ {print $NF}' || true)
    if [ -z "$aligns" ]; then
      echo "      $(basename "$sofile"): sin segmentos LOAD legibles"
      bad=1
      continue
    fi
    while IFS= read -r align; do
      if ! [[ "$align" =~ ^2\*\*(1[4-9]|[2-9][0-9])$ ]]; then
        echo "      $(basename "$sofile"): alineación $align"
        bad=1
      fi
    done <<<"$aligns"
  done < <(find "$dir/base/lib" -name '*.so')
  if [ "$count" -eq 0 ]; then
    fail "no hay librerías nativas que comprobar"
  elif [ "$bad" -eq 0 ]; then
    pass "alineación ≥ 16 KB en las $count librerías nativas"
  else
    fail "hay librerías nativas sin alineación de 16 KB"
  fi
}

verify_ios() {
  local ipa
  ipa=$(ls "$BUILD_ROOT"/ios/ipa/*.ipa 2>/dev/null | head -1 || true)
  local dir="$VERIFY_DIR/ios"
  echo "🔍 iOS (${ipa:-sin IPA})"
  if [ -z "$ipa" ]; then
    fail "no hay IPA en $BUILD_ROOT/ios/ipa/"
    return
  fi
  rm -rf "$dir" && mkdir -p "$dir"
  unzip -q "$ipa" -d "$dir"
  local app="$dir/Payload/Runner.app"

  check_binary_strings "App.framework/App" "$app/Frameworks/App.framework/App"

  if [ -n "$(find "$app" -name '.env')" ]; then
    fail "la IPA lleva un .env empaquetado"
  else
    pass "sin .env empaquetado"
  fi

  check_equal "CFBundleShortVersionString" "$VERSION_NAME" \
    "$(plutil -extract CFBundleShortVersionString raw "$app/Info.plist" 2>/dev/null || true)"
  check_equal "CFBundleVersion" "$VERSION_CODE" \
    "$(plutil -extract CFBundleVersion raw "$app/Info.plist" 2>/dev/null || true)"
}

verify_web() {
  local dir="$BUILD_ROOT/web"
  echo "🔍 Web ($dir)"
  if [ ! -f "$dir/main.dart.js" ]; then
    fail "no existe $dir/main.dart.js"
    return
  fi
  local js
  js=$(cat "$dir"/main.dart.js*)
  if grep -qF "$MARKER" <<<"$js"; then
    pass "main.dart.js: marca de compilación prod/api-bfstay/debug=false"
  else
    fail "main.dart.js: falta la marca esperada"
  fi
  local cloud_files
  cloud_files=$(grep -rlF "$CLOUD_HOST" "$dir" || true)
  if [ -n "$cloud_files" ]; then
    fail "contiene la URL directa de Supabase Cloud en: $(echo "$cloud_files" | tr '\n' ' ')"
  else
    pass "sin URL directa de Supabase Cloud en $dir"
  fi
  if [ -n "$(find "$dir" -name '.env')" ]; then
    fail "$dir lleva un .env"
  else
    pass "sin .env empaquetado"
  fi
  local web_version web_build
  web_version=$(python3 -I -c "import json,sys; print(json.load(open(sys.argv[1])).get('version',''))" "$dir/version.json" 2>/dev/null || true)
  web_build=$(python3 -I -c "import json,sys; print(json.load(open(sys.argv[1])).get('build_number',''))" "$dir/version.json" 2>/dev/null || true)
  check_equal "version.json version" "$VERSION_NAME" "$web_version"
  check_equal "version.json build_number" "$VERSION_CODE" "$web_build"
}

# ── Ejecución ───────────────────────────────────────────────────────────────
if $BUILD; then
  echo "🧹 Limpiando proyecto..."
  fvm flutter clean
  fvm flutter pub get
  for platform in "${PLATFORMS[@]}"; do
    "build_$platform"
  done
  # flutter clean borra ios/Pods: se restauran para que iOS siga compilando
  echo "🍏 Restaurando pods de iOS..."
  (cd ios && pod install)
  echo ""
fi

SUMMARY=()
TOTAL_FAILS=0
for platform in "${PLATFORMS[@]}"; do
  PLATFORM_FAILS=0
  "verify_$platform"
  echo ""
  if [ "$PLATFORM_FAILS" -eq 0 ]; then
    SUMMARY+=("✅ $platform")
  else
    SUMMARY+=("❌ $platform ($PLATFORM_FAILS fallos)")
    TOTAL_FAILS=$((TOTAL_FAILS + PLATFORM_FAILS))
  fi
done

echo "══════════ Resumen ($VERSION_NAME+$VERSION_CODE) ══════════"
printf '   %s\n' "${SUMMARY[@]}"
if [ "$TOTAL_FAILS" -ne 0 ]; then
  exit 1
fi
echo "🎉 Todo correcto"
