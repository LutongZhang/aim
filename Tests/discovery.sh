#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
out=Tests/Discovery
mkdir -p "$out/frames"
for f in TestAssets/Commons/{1-0,2-3}.webm TestAssets/Special/{dogs,street,running}.webm; do
  ffmpeg -y -loglevel error -ss 2 -i "$f" -frames:v 1 -q:v 2 "$out/frames/$(basename "$f" .webm).jpg"
done
swiftc -module-cache-path "$dir/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift "$out/main.swift" -o "$dir/run"
"$dir/run" "$out/raw.json" TestAssets/Discovery/*.jpg "$out"/frames/*.jpg
python3 "$out/report.py"
