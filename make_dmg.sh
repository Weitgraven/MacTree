#!/bin/bash
# Builds MacTree.app and packages it into MacTree.dmg, with a styled drag-to-Applications window.
# Finder lays out the window, so macOS may ask to let your terminal control Finder.
set -euo pipefail
cd "$(dirname "$0")"

MOUNT="/Volumes/MacTree"
if [ -e "$MOUNT" ]; then echo "Eject the MacTree disk first: $MOUNT is in use." >&2; exit 1; fi

./build_app.sh

WORK="$(mktemp -d)"
trap 'hdiutil detach -quiet -force "$MOUNT" 2>/dev/null || true; rm -rf "$WORK"' EXIT
mkdir -p "$WORK/stage/.background"
ditto MacTree.app "$WORK/stage/MacTree.app"
ln -s /Applications "$WORK/stage/Applications"
cp Resources/dmg-background.tiff "$WORK/stage/.background/background.tiff"

hdiutil create -quiet -volname MacTree -srcfolder "$WORK/stage" -fs HFS+ -format UDRW "$WORK/rw.dmg"
hdiutil attach -quiet -noautoopen "$WORK/rw.dmg"

osascript <<'EOF'
with timeout of 40 seconds
  tell application "Finder"
    tell disk "MacTree"
      open
      set w to container window
      set current view of w to icon view
      set toolbar visible of w to false
      set statusbar visible of w to false
      set bounds of w to {300, 200, 960, 648}
      set o to icon view options of w
      set arrangement of o to not arranged
      set icon size of o to 128
      set text size of o to 13
      set background picture of o to file ".background:background.tiff"
      set position of item "MacTree.app" to {165, 170}
      set position of item "Applications" to {495, 170}
      update without registering applications
      delay 1
      close
    end tell
  end tell
end timeout
EOF

# Finder writes the layout a moment after the window closes.
for _ in $(seq 20); do [ -f "$MOUNT/.DS_Store" ] && break; sleep 0.5; done
[ -f "$MOUNT/.DS_Store" ] || { echo "Finder did not save the window layout." >&2; exit 1; }
rm -rf "$MOUNT/.fseventsd"
sync
hdiutil detach -quiet "$MOUNT"
hdiutil convert -quiet "$WORK/rw.dmg" -format UDZO -imagekey zlib-level=9 -ov -o MacTree.dmg
echo "Built MacTree.dmg"
