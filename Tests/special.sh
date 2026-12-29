#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
python3 Tests/Special/inputs.py "$dir"
swiftc -module-cache-path "$dir/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift Tests/Special/main.swift -o "$dir/special"
"$dir/special" "$dir/inputs.json" "$dir/data.json"
python3 Tests/Special/run.py "$dir/data.json"
python3 Tests/Special/verify_geometry.py
