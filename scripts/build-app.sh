#!/bin/bash
# Builds MacMiner and assembles MacMiner.app in build/.
#
# The values (version, bundle id, signing…) live in config/app.env; environment
# variables of the same name take precedence:
#
#   scripts/build-app.sh                 # ad-hoc signing (personal use)
#   SIGN_IDENTITY="Developer ID Application: Name (TEAMID)" scripts/build-app.sh
#                                        # Developer ID signing + hardened runtime (for notarization)
set -euo pipefail
cd "$(dirname "$0")/.."

# Load config/app.env without overriding what comes from the environment.
while IFS='=' read -r key value; do
  [[ "$key" =~ ^[A-Z_][A-Z0-9_]*$ ]] || continue
  if [ -z "${!key+x}" ]; then
    value="${value%\"}"; value="${value#\"}"
    export "$key=$value"
  fi
done < config/app.env

BUILD_NUMBER="${BUILD_NUMBER:-$(git rev-list --count HEAD 2>/dev/null || echo 1)}"
APP="build/${APP_NAME}.app"

if [ -z "${DEVELOPER_DIR:-}" ] && [ -d /Applications/Xcode.app ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

echo "› swift build (release)"
swift build -c release --product MacMiner
BIN="$(swift build -c release --show-bin-path)/MacMiner"

echo "› assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/MacMiner"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>${APP_NAME}</string>
  <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
  <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
  <key>CFBundleExecutable</key><string>MacMiner</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>${VERSION}</string>
  <key>CFBundleVersion</key><string>${BUILD_NUMBER}</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleDevelopmentRegion</key><string>${DEVELOPMENT_REGION}</string>
  <key>LSMinimumSystemVersion</key><string>${MIN_MACOS}</string>
  <key>LSUIElement</key><true/>
  <key>LSApplicationCategoryType</key><string>${APP_CATEGORY}</string>
  <key>NSHumanReadableCopyright</key><string>${COPYRIGHT}</string>
</dict>
</plist>
PLIST

echo "› icon"
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"
"$APP/Contents/MacOS/MacMiner" --render-icon "$ICONSET"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

if [ -n "${SIGN_IDENTITY:-}" ]; then
  echo "› signing: $SIGN_IDENTITY"
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
else
  echo "› ad-hoc signing"
  codesign --force --sign - "$APP"
fi
codesign --verify --strict "$APP"
echo "✓ $APP ready (v$VERSION, build $BUILD_NUMBER)"
