#!/bin/bash
# Builds MacTree.app and packages it into MacTree.dmg (drag-to-Applications layout).
set -euo pipefail
cd "$(dirname "$0")"

./build_app.sh

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto MacTree.app "$STAGE/MacTree.app"
ln -s /Applications "$STAGE/Applications"

hdiutil create -volname MacTree -srcfolder "$STAGE" -format UDZO -ov MacTree.dmg >/dev/null
echo "Built MacTree.dmg"
