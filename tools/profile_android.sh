#!/usr/bin/env bash
# Run once per installed build. No app data, battery statistics or logs are erased.
set -euo pipefail
adb_bin=${ADB:-${ANDROID_HOME:-$HOME/Library/Android/sdk}/platform-tools/adb}
app=az.paqon.durak
device() { "$adb_bin" "$@"; }
if ! device get-state 2>/dev/null | grep -qx device; then
  echo "Connect one authorized device or select ANDROID_SERIAL." >&2
  exit 2
fi
model=$(device shell getprop ro.product.model | tr -d '\r')
if [[ "$model" != ANY-LX1 ]]; then
  echo "Expected ANY-LX1, got $model" >&2
  exit 2
fi
out=$(mktemp -d "${TMPDIR:-/tmp}/paqon-profile.XXXXXX")
echo "Local results $out"
device shell dumpsys package "$app" | grep -E 'versionCode=|versionName=' > "$out/version"
entry=$(device shell cmd package resolve-activity --brief "$app" | tail -1 | tr -d '\r')
[[ "$entry" == "$app/"* ]] || { echo "Launcher unavailable" >&2; exit 1; }
read -rp "End active games before force-stop. Press Enter to start. "
start=$(device shell date '+%m-%d %H:%M:%S.000' | tr -d '\r')
device shell am force-stop "$app"
device shell am start -W -n "$entry" | tee "$out/start"
snapshot() {
  device shell dumpsys meminfo "$app" > "$out/$1.memory"
  device shell dumpsys battery > "$out/$1.battery"
  device shell dumpsys thermalservice > "$out/$1.thermal"
}
for scene in lobby table inbox resume; do
  read -rp "Prepare $scene and press Enter. "
  if [[ "$scene" == resume ]]; then
    device shell input keyevent KEYCODE_HOME
    sleep 10
    snapshot background
    device shell am start -W -n "$entry" > "$out/resume.start"
  fi
  snapshot "$scene-before"
  device shell dumpsys gfxinfo "$app" reset > /dev/null
  echo "Interact normally for 30 seconds."
  for sample in {1..30}; do
    sleep 1
    layer=$(device shell dumpsys SurfaceFlinger --list | tr -d '\r' | awk '/SurfaceView/ && /az.paqon.durak/ && !/Background/ {print; exit}')
    if [[ -n "$layer" && "$layer" != *"'"* ]]; then
      device shell "dumpsys SurfaceFlinger --latency '$layer'" >> "$out/$scene.frames"
    fi
  done
  device shell dumpsys gfxinfo "$app" framestats > "$out/$scene.gfx"
  snapshot "$scene-after"
done
device logcat -b events -d -T "$start" -s am_crash am_anr |
  awk '/az.paqon.durak/{ print $1,$2,$6 }' > "$out/crash-anr"
echo "Compare TotalTime and memory snapshots. Use unique valid SurfaceFlinger presentation timestamps only."
echo "Missing GPU, battery charge counter or frame data means unmeasured. gfxinfo alone cannot establish Godot FPS."
