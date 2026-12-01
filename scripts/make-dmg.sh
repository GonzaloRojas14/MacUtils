#!/bin/zsh
# Arma build/MacUtils-<versión>.dmg para publicar en GitHub Releases:
# la app + un acceso directo a Aplicaciones para arrastrarla.
#
# Va firmada "ad hoc" a propósito: un certificado de desarrollo solo vale en la
# Mac que lo creó y lleva el mail del autor. Sin la cuenta paga de Apple
# (Developer ID + notarización), macOS pide habilitarla una vez con
# "Abrir igual" (ver docs/INSTALACION.md).
set -euo pipefail

cd "$(dirname "$0")/.."
MACUTILS_ADHOC=1 ./scripts/build-app.sh

VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
DMG="build/MacUtils-$VERSION.dmg"
STAGING="build/dmg"

echo "→ Armando $DMG…"
rm -rf "$STAGING" "$DMG"
mkdir -p "$STAGING"
cp -R build/MacUtils.app "$STAGING/"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "MacUtils $VERSION" -srcfolder "$STAGING" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGING"
echo "✓ $DMG ($(du -h "$DMG" | cut -f1))"
