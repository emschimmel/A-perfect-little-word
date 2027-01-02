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

# Work around Command Line Tools 27.2 where the macOS 27.2 SDK build fails
# with missing SwiftUI macro plugin (SwiftUIMacros/StateMacro). The 26.5 SDK
# installed alongside it works with the same toolchain.
if [ -z "${SDKROOT:-}" ]; then
  DEFAULT_SDK="$(xcrun --sdk macosx --show-sdk-path 2>/dev/null || true)"
  DEFAULT_SDK_NAME="$(basename "$DEFAULT_SDK")"
  if [ "$DEFAULT_SDK_NAME" = "MacOSX.sdk" ]; then
    DEFAULT_SDK_NAME="$(readlink "$DEFAULT_SDK" 2>/dev/null || echo "$DEFAULT_SDK_NAME")"
  fi
  if [ "$DEFAULT_SDK_NAME" = "MacOSX27.2.sdk" ] \
     && [ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk" ]; then
    export SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
    echo "Using SDK workaround: $SDKROOT" >&2
  fi
fi

if [ -n "${SWIFT_BUILD_SCRATCH_PATH:-}" ]; then
  swift build -c release --package-path App --scratch-path "$SWIFT_BUILD_SCRATCH_PATH"
  BIN_DIR="$(swift build -c release --package-path App --scratch-path "$SWIFT_BUILD_SCRATCH_PATH" --show-bin-path)"
else
  swift build -c release --package-path App
  BIN_DIR="$(swift build -c release --package-path App --show-bin-path)"
fi
BIN="$BIN_DIR/$EXE"
RESOURCES="$BIN_DIR/App_APerfectLittleWorld.bundle"
SHARED_RESOURCES="$BIN_DIR/Shared_Shared.bundle"
[ -d "$RESOURCES" ] || { echo "Missing SwiftPM resource bundle: $RESOURCES" >&2; exit 1; }
[ -d "$SHARED_RESOURCES" ] || { echo "Missing SwiftPM resource bundle: $SHARED_RESOURCES" >&2; exit 1; }
if [ -f "$SHARED_RESOURCES/Contents/Resources/game-config.yml" ]; then
  SHARED_RESOURCE_DIR="Contents/Resources"
elif [ -f "$SHARED_RESOURCES/game-config.yml" ]; then
  SHARED_RESOURCE_DIR="."
else
  echo "Missing game-config.yml in SwiftPM resource bundle: $SHARED_RESOURCES" >&2
  exit 1
fi

APP_PARENT="$(dirname "$APP")"
mkdir -p "$APP_PARENT"
STAGING="$(mktemp -d "$APP.tmp.XXXXXX")"
STAGED_APP="$STAGING/$NAME.app"
BACKUP="$STAGING/previous.app"

cleanup() {
  result=$?
  trap - EXIT
  if [ "$result" -ne 0 ] && [ -e "$BACKUP" ] && [ ! -e "$APP" ]; then
    mv "$BACKUP" "$APP" || echo "Could not restore previous app bundle: $APP" >&2
  fi
  rm -rf "$STAGING"
  return "$result"
}
trap cleanup EXIT

mkdir -p "$STAGED_APP/Contents/MacOS" "$STAGED_APP/Contents/Resources"
cp "$BIN" "$STAGED_APP/Contents/MacOS/$EXE"
cp -R "$RESOURCES" "$STAGED_APP/Contents/Resources/App_APerfectLittleWorld.bundle"
# Copy the declared resource only: incremental SwiftPM builds can retain removed files.
STAGED_SHARED_RESOURCES="$STAGED_APP/Contents/Resources/Shared_Shared.bundle"
mkdir -p "$STAGED_SHARED_RESOURCES/$SHARED_RESOURCE_DIR"
if [ "$SHARED_RESOURCE_DIR" = "Contents/Resources" ]; then
  cp "$SHARED_RESOURCES/Contents/Info.plist" "$STAGED_SHARED_RESOURCES/Contents/Info.plist"
fi
cp "$SHARED_RESOURCES/$SHARED_RESOURCE_DIR/game-config.yml" "$STAGED_SHARED_RESOURCES/$SHARED_RESOURCE_DIR/game-config.yml"
swift scripts/draw-app-icon.swift "$STAGING/AppIcon.iconset"
iconutil -c icns "$STAGING/AppIcon.iconset" -o "$STAGED_APP/Contents/Resources/AppIcon.icns"
cat > "$STAGED_APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundleExecutable</key><string>$EXE</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIdentifier</key><string>local.aperfectlittleworld</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSLocalNetworkUsageDescription</key><string>Find and connect to other villages on your local network.</string>
  <key>NSBonjourServices</key><array><string>_aplworld._tcp</string></array>
</dict>
</plist>
PL
codesign --force --sign - "$STAGED_APP"
if [ -e "$APP" ]; then
  mv "$APP" "$BACKUP"
fi
if ! mv "$STAGED_APP" "$APP"; then
  echo "Could not install new app bundle: $APP" >&2
  exit 1
fi
echo "Built $APP"
current_date_time=$(date)
echo "Current date and time: $current_date_time"
