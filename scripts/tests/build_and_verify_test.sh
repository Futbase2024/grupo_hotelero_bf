#!/bin/bash
#
# Tests de build_and_verify.sh sin compilar (§4.3.4 del plan de la 1.0.58).
#
# Monta artefactos falsos (web, IPA y AAB) en un directorio temporal y ejecuta
#   BFSTAY_BUILD_ROOT=<tmp> ./build_and_verify.sh --no-build <plataforma>
# comprobando que pasa con artefactos buenos y que FALLA con la URL de Cloud,
# un .env empaquetado, la versión desalineada o sin la marca de compilación.
#
# Uso: scripts/tests/build_and_verify_test.sh

set -euo pipefail
cd "$(dirname "$0")/../.."

VERIFY="./build_and_verify.sh"
URL=$(python3 -I -c "import json; print(json.load(open('config/prod.json'))['SUPABASE_URL'])")
MARKER="BFSTAY_BUILD|env=prod|url=$URL|debug=false"
CLOUD="https://qwepisgdqlmqfxwqkztz.supabase.co"
PUBSPEC_VERSION=$(grep -E '^version:' pubspec.yaml | awk '{print $2}')
VERSION="${PUBSPEC_VERSION%%+*}"
BUILD="${PUBSPEC_VERSION##*+}"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/bfstay_verify_test.XXXXXX")
trap 'rm -rf "$TMP"' EXIT

PASSED=0
FAILED=0
OUTPUT=""
EXIT_CODE=0

# ── Fixtures ────────────────────────────────────────────────────────────────
# make_web <root> <contenido main.dart.js> [version] [build]
make_web() {
  local root="$1" js="$2" version="${3:-$VERSION}" build="${4:-$BUILD}"
  mkdir -p "$root/web/assets"
  printf 'var a=1;\n%s\n' "$js" > "$root/web/main.dart.js"
  printf '{"app_name":"bf_stay","version":"%s","build_number":"%s","package_name":"bf_stay"}\n' \
    "$version" "$build" > "$root/web/version.json"
}

# make_ios <root> <cadena en App> [version] [build] [con_env]
make_ios() {
  local root="$1" content="$2" version="${3:-$VERSION}" build="${4:-$BUILD}" with_env="${5:-no}"
  local work="$root/ios_work"
  local app="$work/Payload/Runner.app"
  mkdir -p "$app/Frameworks/App.framework/flutter_assets" "$root/ios/ipa"
  printf 'padding-padding\n%s\npadding-padding\n' "$content" > "$app/Frameworks/App.framework/App"
  plutil -create xml1 "$app/Info.plist"
  plutil -insert CFBundleShortVersionString -string "$version" "$app/Info.plist"
  plutil -insert CFBundleVersion -string "$build" "$app/Info.plist"
  if [ "$with_env" = "con_env" ]; then
    echo "ENVIRONMENT=dev" > "$app/Frameworks/App.framework/flutter_assets/.env"
  fi
  (cd "$work" && zip -qr "$root/ios/ipa/bf_stay.ipa" Payload)
  rm -rf "$work"
}

# make_android <root> <cadena en libapp.so> [version] [build] [con_env]
make_android() {
  local root="$1" content="$2" version="${3:-$VERSION}" build="${4:-$BUILD}" with_env="${5:-no}"
  local work="$root/aab_work"
  mkdir -p "$work/base/lib/arm64-v8a" "$work/base/manifest" "$root/app/outputs/bundle/release"
  printf 'padding-padding\n%s\npadding-padding\n' "$content" > "$work/base/lib/arm64-v8a/libapp.so"
  # Manifiesto protobuf mínimo: dos XmlAttribute (2 = nombre, 3 = valor) anidados.
  python3 -I - "$work/base/manifest/AndroidManifest.xml" "$version" "$build" <<'PY'
import sys

def field(number, payload):
    out, length = bytearray([(number << 3) | 2]), len(payload)
    while True:
        byte = length & 0x7F
        length >>= 7
        out.append(byte | (0x80 if length else 0))
        if not length:
            break
    return bytes(out) + payload

def attribute(name, value):
    return field(2, name.encode()) + field(3, value.encode())

path, version, build = sys.argv[1:4]
element = field(4, attribute('versionCode', build)) + field(4, attribute('versionName', version))
with open(path, 'wb') as handle:
    handle.write(field(1, field(1, element)))
PY
  if [ "$with_env" = "con_env" ]; then
    mkdir -p "$work/base/assets/flutter_assets"
    echo "ENVIRONMENT=dev" > "$work/base/assets/flutter_assets/.env"
  fi
  (cd "$work" && zip -qr "$root/app/outputs/bundle/release/app-release.aab" base)
  rm -rf "$work"
}

# ── Ejecución y aserciones ──────────────────────────────────────────────────
run_verify() {
  local root="$1" platform="$2"
  set +e
  OUTPUT=$(BFSTAY_BUILD_ROOT="$root" "$VERIFY" --no-build "$platform" 2>&1)
  EXIT_CODE=$?
  set -e
}

# check <nombre> <exit esperado> [texto que debe aparecer]...
check() {
  local name="$1" expected_exit="$2"
  shift 2
  local ok=true missing=""
  [ "$EXIT_CODE" -eq "$expected_exit" ] || ok=false
  local text
  for text in "$@"; do
    if ! grep -qF -- "$text" <<<"$OUTPUT"; then
      ok=false
      missing="$missing [falta: $text]"
    fi
  done
  if $ok; then
    echo "✅ $name"
    PASSED=$((PASSED + 1))
  else
    echo "❌ $name (exit $EXIT_CODE, esperado $expected_exit)$missing"
    echo "$OUTPUT" | sed 's/^/      /'
    FAILED=$((FAILED + 1))
  fi
}

new_root() {
  local root="$TMP/$1"
  rm -rf "$root" && mkdir -p "$root"
  echo "$root"
}

# ── Web ─────────────────────────────────────────────────────────────────────
r=$(new_root web_ok); make_web "$r" "console.log(\"$MARKER\")"
run_verify "$r" web
check "web: artefacto correcto pasa" 0 "✅ web" "Todo correcto"

r=$(new_root web_cloud); make_web "$r" "console.log(\"$MARKER\");var u=\"$CLOUD\""
run_verify "$r" web
check "web: con la URL de Cloud falla" 1 "contiene la URL directa de Supabase Cloud"

r=$(new_root web_env); make_web "$r" "console.log(\"$MARKER\")"; echo "ENVIRONMENT=dev" > "$r/web/assets/.env"
run_verify "$r" web
check "web: con .env falla" 1 "lleva un .env"

r=$(new_root web_version); make_web "$r" "console.log(\"$MARKER\")" "1.0.56" "56"
run_verify "$r" web
check "web: versión desalineada falla" 1 "version.json version: esperado '$VERSION'" \
  "version.json build_number: esperado '$BUILD'"

r=$(new_root web_debug); make_web "$r" "console.log(\"BFSTAY_BUILD|env=dev|url=$URL|debug=true\")"
run_verify "$r" web
check "web: marca de dev/debug falla" 1 "main.dart.js: falta la marca esperada"

r=$(new_root web_missing)
run_verify "$r" web
check "web: sin build falla" 1 "no existe"

# ── iOS ─────────────────────────────────────────────────────────────────────
r=$(new_root ios_ok); make_ios "$r" "$MARKER"
run_verify "$r" ios
check "ios: IPA correcta pasa" 0 "✅ ios" "CFBundleVersion: $BUILD"

r=$(new_root ios_cloud); make_ios "$r" "$MARKER $CLOUD"
run_verify "$r" ios
check "ios: con la URL de Cloud falla" 1 "contiene la URL directa de Supabase Cloud"

r=$(new_root ios_env); make_ios "$r" "$MARKER" "$VERSION" "$BUILD" con_env
run_verify "$r" ios
check "ios: con .env falla" 1 "la IPA lleva un .env empaquetado"

r=$(new_root ios_version); make_ios "$r" "$MARKER" "1.0.56" "56"
run_verify "$r" ios
check "ios: versión desalineada falla" 1 "CFBundleShortVersionString: esperado '$VERSION'" \
  "CFBundleVersion: esperado '$BUILD'"

r=$(new_root ios_debug); make_ios "$r" "BFSTAY_BUILD|env=prod|url=$URL|debug=true"
run_verify "$r" ios
check "ios: marca con debug=true falla" 1 "falta la marca esperada (encontrada: BFSTAY_BUILD|env=prod|url=$URL|debug=true)"

r=$(new_root ios_missing)
run_verify "$r" ios
check "ios: sin IPA falla" 1 "no hay IPA"

# ── Android ─────────────────────────────────────────────────────────────────
# libapp.so falso no es un ELF: la alineación siempre falla aquí (también se
# prueba). El resto de comprobaciones deben salir bien o mal según el caso.
r=$(new_root android_ok); make_android "$r" "$MARKER"
run_verify "$r" android
check "android: cadenas y versión correctas; .so ilegible falla" 1 \
  "✅ libapp.so arm64-v8a: marca de compilación" "✅ libapp.so arm64-v8a: sin URL directa" \
  "✅ sin .env empaquetado" "✅ versionName: $VERSION" "✅ versionCode: $BUILD" \
  "sin segmentos LOAD legibles"

r=$(new_root android_cloud); make_android "$r" "$MARKER $CLOUD"
run_verify "$r" android
check "android: con la URL de Cloud falla" 1 "libapp.so arm64-v8a: contiene la URL directa"

r=$(new_root android_env); make_android "$r" "$MARKER" "$VERSION" "$BUILD" con_env
run_verify "$r" android
check "android: con .env falla" 1 "el AAB lleva un .env empaquetado"

r=$(new_root android_version); make_android "$r" "$MARKER" "1.0.56" "56"
run_verify "$r" android
check "android: versión desalineada falla" 1 "versionName: esperado '$VERSION'" \
  "versionCode: esperado '$BUILD'"

r=$(new_root android_missing)
run_verify "$r" android
check "android: sin AAB falla" 1 "no existe"

# ── Opciones ────────────────────────────────────────────────────────────────
set +e
OUTPUT=$(BFSTAY_BUILD_ROOT="$TMP/x" "$VERIFY" web 2>&1); EXIT_CODE=$?
set -e
check "BFSTAY_BUILD_ROOT sin --no-build se rechaza" 2 "solo se puede usar con --no-build"

set +e
OUTPUT=$("$VERIFY" --no-build 2>&1); EXIT_CODE=$?
set -e
check "sin plataforma muestra el uso" 2 "Uso:"

echo ""
echo "Resultado: $PASSED correctos, $FAILED fallidos"
[ "$FAILED" -eq 0 ]
