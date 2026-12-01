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

# Firma "ad hoc" (sin cuenta de desarrollador). Alcanza para usarla en tu Mac.
codesign --force --sign - "$APP"
echo "✓ Lista: $APP"

if [[ "${1:-}" == "--install" ]]; then
    echo "→ Instalando en /Applications…"
    pkill -x MacUtils 2>/dev/null || true
    rm -rf /Applications/MacUtils.app
    cp -R "$APP" /Applications/MacUtils.app
    # La firma ad hoc cambia en cada compilación y macOS deja de reconocer el
    # permiso de Accesibilidad (pegado automático). Se borra el viejo para que
    # Ajustes lo vuelva a pedir.
    tccutil reset Accessibility io.github.gonzalorojas14.MacUtils >/dev/null 2>&1 || true
    open /Applications/MacUtils.app
    echo "✓ MacUtils instalada y abierta (mirá la barra de menú)."
fi
