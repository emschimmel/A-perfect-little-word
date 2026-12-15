#!/bin/sh
# Builds "A Perfect Little World.app" with the Command Line Tools only (no Xcode).
set -e
cd "$(dirname "$0")/.."
NAME="A Perfect Little World"
EXE="APerfectLittleWorld"
APP="${1:-build/$NAME.app}"

if [ "$#" -gt 1 ]; then
  echo "Usage: $0 [output.app]" >&2
  exit 2
fi
if [ -e "$APP" ]; then
  echo "Refusing to overwrite existing app bundle: $APP" >&2
  exit 1
fi

swift build -c release --package-path App
BIN_DIR="$(swift build -c release --package-path App --show-bin-path)"
BIN="$BIN_DIR/$EXE"
RESOURCES="$BIN_DIR/App_APerfectLittleWorld.bundle"
[ -d "$RESOURCES" ] || { echo "Missing SwiftPM resource bundle: $RESOURCES" >&2; exit 1; }

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$EXE"
cp -R "$RESOURCES" "$APP/Contents/Resources/App_APerfectLittleWorld.bundle"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleExecutable</key><string>$EXE</string>
  <key>CFBundleIdentifier</key><string>local.aperfectlittleworld</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PL
codesign --force --sign - "$APP"
echo "Built $APP"
