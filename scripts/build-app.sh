#!/bin/bash
# Compila MacMiner e assembla MacMiner.app in build/.
#
#   scripts/build-app.sh                 # firma ad-hoc (uso personale)
#   SIGN_IDENTITY="Developer ID Application: Nome (TEAMID)" scripts/build-app.sh
#                                        # firma Developer ID + hardened runtime (per la notarizzazione)
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${VERSION:-0.1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
BUNDLE_ID="${BUNDLE_ID:-it.filippoverni.macminer}"
APP="build/MacMiner.app"

if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

echo "› swift build (release)"
swift build -c release --product MacMiner
BIN="$(swift build -c release --show-bin-path)/MacMiner"

echo "› assemblo $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/MacMiner"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>MacMiner</string>
  <key>CFBundleDisplayName</key><string>MacMiner</string>
  <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
  <key>CFBundleExecutable</key><string>MacMiner</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleDevelopmentRegion</key><string>it</string>
  <key>LSMinimumSystemVersion</key><string>15.0</string>
  <key>LSUIElement</key><true/>
  <key>LSApplicationCategoryType</key><string>public.app-category.casual-games</string>
  <key>NSHumanReadableCopyright</key><string>MacMiner</string>
</dict>
</plist>
PLIST

echo "› icona"
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"
"$APP/Contents/MacOS/MacMiner" --render-icon "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

if [ -n "${SIGN_IDENTITY:-}" ]; then
  echo "› firma: $SIGN_IDENTITY"
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
else
  echo "› firma ad-hoc"
  codesign --force --sign - "$APP"
fi
codesign --verify --strict "$APP"
echo "✓ $APP pronto (v$VERSION, build $BUILD_NUMBER)"
