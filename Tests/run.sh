#!/bin/bash
set -euo pipefail
if [[ -n "${AIM_MEDIA:-}" && "$AIM_MEDIA" != /* ]]; then AIM_MEDIA="$PWD/$AIM_MEDIA"; fi
cd "$(dirname "$0")/.."
if [[ "${1:-}" == "--style-study" && "$#" -ne 2 ]]; then
  echo 'Usage: ./Tests/run.sh --style-study OUTPUT.json' >&2
  exit 2
fi
if [[ "${1:-}" == "--style-study" || "${1:-}" == "--subject" || "${1:-}" == "--tap" || "${1:-}" == "--tap-shot" || "${1:-}" == "--tap-modes" || "${1:-}" == "--tap-ai-prepare" || "${1:-}" == "--tap-ai-evaluate" || "${1:-}" == --discover-ai-* ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  sources=(Tests/Subject/main.swift)
  if [[ "$1" != "--subject" ]]; then sources=(Tests/Subject/Tap/*.swift); fi
  swiftc -module-cache-path "$tmp/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift Aim/Composition.swift "${sources[@]}" -o "$tmp/subject"
  "$tmp/subject" "$@"
  exit 0
fi
if [[ "${1:-}" == "--discovery" ]]; then exec ./Tests/discovery.sh; fi
if [[ "${1:-}" == "--special" ]]; then exec ./Tests/special.sh; fi
run=$(mktemp -d "${TMPDIR:-/tmp}/AimTests.XXXXXXXX")
echo "Test logs: $run"
if [[ "${1:-}" == "--field-test" || "${1:-}" == "--offline" || "${1:-}" == "" ]]; then
  swiftc -module-cache-path "$run/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift Aim/FieldTrial.swift Tests/FieldTrial/main.swift -o "$run/field-test"
  "$run/field-test"
  if [[ "${1:-}" == "--field-test" ]]; then exit 0; fi
fi
if [[ "${1:-}" == "--closed-loop" || "${1:-}" == "" ]]; then
  swiftc -module-cache-path "$run/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift Tests/ClosedLoop/main.swift -o "$run/closed-loop"
  "$run/closed-loop" "$run"
  if [[ "${1:-}" == "--closed-loop" ]]; then exit 0; fi
fi
swiftc -module-cache-path "$run/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift Aim/Composition.swift Tests/main.swift -o "$run/logic"
"$run/logic"
swiftc -module-cache-path "$run/cache" Aim/Guide.swift Aim/LocalView.swift Aim/Photography.swift Aim/Replay.swift Tests/Replay/main.swift -o "$run/replay"
if [[ -n "${AIM_MEDIA:-}" ]]; then
  ffmpeg -v error -i "$AIM_MEDIA" -t 60 -vf 'scale=72:96:force_original_aspect_ratio=increase,crop=72:96,vflip,format=gray' -r 8 -f rawvideo "$run/media.raw"
  "$run/replay" "$run/media.raw"
else
  "$run/replay"
fi
python3 -B -m unittest discover -s Cloud
if [[ "${1:-}" == "--offline" ]]; then exit 0; fi
device=${AIM_SIMULATOR:-}
if [[ -z "$device" ]]; then
  xcrun simctl list devices available -j >"$run/devices.json" || { echo "CoreSimulator unavailable. Offline tests completed."; exit 2; }
  device=$(python3 -c 'import json,sys; ds=[d for k,v in json.load(sys.stdin)["devices"].items() if ".iOS-" in k for d in v if d["name"].startswith("iPhone")]; ds.sort(key=lambda d: (d["state"]!="Booted",d["name"]!="iPhone 16 Pro Max")); print(ds[0]["udid"] if ds else "")' <"$run/devices.json")
fi
[[ -n "$device" ]] || { echo 'No iPhone Simulator'; exit 2; }
xcodebuild test -destination-timeout 10 -scheme AimReplay -project Aim.xcodeproj -destination "platform=iOS Simulator,id=$device" -derivedDataPath "$run/Derived" -resultBundlePath "$run/Aim.xcresult" -parallel-testing-enabled NO
