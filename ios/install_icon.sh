#!/bin/bash
# Usage: bash install_icon.sh /path/to/your-icon-1024.png
# Requires: sips (built into macOS)

SRC="$1"
DEST="$(dirname "$0")/Echoknot/Assets.xcassets/AppIcon.appiconset"

if [ -z "$SRC" ] || [ ! -f "$SRC" ]; then
  echo "Usage: bash install_icon.sh /path/to/icon-1024.png"
  exit 1
fi

echo "Generating icon sizes from: $SRC"

sizes=(40 58 60 80 87 120 152 167 180)
for size in "${sizes[@]}"; do
  sips -z $size $size "$SRC" --out "$DEST/icon-${size}.png" --setProperty format png > /dev/null
  echo "  ✓ icon-${size}.png"
done

sips -z 1024 1024 "$SRC" --out "$DEST/icon-1024.png" --setProperty format png > /dev/null
echo "  ✓ icon-1024.png"

echo "Done — rebuild in Xcode to see new icon."
