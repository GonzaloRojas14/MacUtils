#!/bin/zsh
# Compila MacUtils en modo release y arma build/MacUtils.app.
#
# Uso:
#   ./scripts/build-app.sh            # solo arma la .app
#   ./scripts/build-app.sh --install  # además la copia a /Applications y la abre
set -euo pipefail

cd "$(dirname "$0")/.."
APP="build/MacUtils.app"

echo "→ Compilando (release, arm64)…"
swift build -c release --arch arm64

echo "→ Armando $APP…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --arch arm64 --show-bin-path)/MacUtils" "$APP/Contents/MacOS/MacUtils"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# Firma. Si tenés un certificado "Apple Development" (lo crea Xcode al iniciar
# sesión con tu Apple ID, gratis), se usa ese: macOS reconoce la app por el
# certificado y recuerda los permisos (Accesibilidad, audio) entre compilaciones.
# Si no, firma "ad hoc": funciona igual, pero cada compilación es "otra app" para
# macOS y hay que volver a dar los permisos.
IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | awk '/"Apple Development/ { print $2; exit }')
# Para publicar (make-dmg.sh) se fuerza ad hoc: el certificado de desarrollo
# solo vale en tu Mac y además lleva tu mail adentro.
if [[ "${MACUTILS_ADHOC:-0}" == 1 ]]; then IDENTITY=""; fi
if [[ -n "$IDENTITY" ]]; then
    codesign --force --sign "$IDENTITY" "$APP"
    echo "✓ Lista: $APP (firmada con tu certificado: los permisos se mantienen)"
else
    codesign --force --sign - "$APP"
    echo "✓ Lista: $APP (firma ad hoc: después de instalar hay que volver a dar los permisos)"
fi

if [[ "${1:-}" == "--install" ]]; then
    echo "→ Instalando en /Applications…"
    pkill -x MacUtils 2>/dev/null || true
    rm -rf /Applications/MacUtils.app
    cp -R "$APP" /Applications/MacUtils.app
    # Con firma ad hoc, el permiso viejo de Accesibilidad queda apuntando a la
    # compilación anterior y no sirve: se borra para que macOS lo vuelva a pedir.
    if [[ -z "$IDENTITY" ]]; then
        tccutil reset Accessibility io.github.gonzalorojas14.MacUtils >/dev/null 2>&1 || true
    fi
    open /Applications/MacUtils.app
    echo "✓ MacUtils instalada y abierta (mirá la barra de menú)."
fi
