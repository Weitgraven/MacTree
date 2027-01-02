#!/bin/bash
# Builds MacTree.app on a Mac with Xcode or the Command Line Tools installed.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
BIN="$(swift build -c release --show-bin-path)/MacTree"

APP="MacTree.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp "$BIN" "$APP/Contents/MacOS/MacTree"

# macOS gives an app the look of the SDK it was built with. SwiftPM records the oldest
# supported version instead, which would switch Liquid Glass off.
vtool -set-build-version macos 13.0 "$(xcrun --sdk macosx --show-sdk-version)" -replace \
    -output "$APP/Contents/MacOS/MacTree" "$APP/Contents/MacOS/MacTree"

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>MacTree</string>
  <key>CFBundleDisplayName</key><string>MacTree</string>
  <key>CFBundleIdentifier</key><string>com.local.mactree</string>
  <key>CFBundleExecutable</key><string>MacTree</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>2.0</string>
  <key>CFBundleVersion</key><string>3</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP" 2>/dev/null || true
echo "Built $APP — run: open $APP"
