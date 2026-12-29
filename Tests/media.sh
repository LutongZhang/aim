#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
assets="${AIM_ASSETS:-TestAssets/Commons}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc -module-cache-path "$tmp/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift Tests/Media/main.swift -o "$tmp/photo"
"$tmp/photo" "$assets"/*.jpg
swiftc -module-cache-path "$tmp/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift Aim/Replay.swift Tests/Replay/main.swift -o "$tmp/replay"
for video in "$assets"/*.webm; do
  echo "$(basename "$video")"
  ffmpeg -y -v error -i "$video" -t 60 -vf 'scale=72:96:force_original_aspect_ratio=increase,crop=72:96,vflip,format=gray' -r 8 -f rawvideo "$tmp/movie.raw"
  "$tmp/replay" "$tmp/movie.raw" | grep '^Fixture frames'
done
