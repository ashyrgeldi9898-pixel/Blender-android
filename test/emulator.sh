#!/usr/bin/env bash
# Install the APK on an Android emulator, start it and check that it draws and reacts to a mouse.
# The emulator translates ARM code and draws in software, so this says nothing about speed or about
# the drivers of phones.
# Usage: emulator.sh <apk> <output directory>
set -uo pipefail
apk="$1"
out="$2"
package=org.blender.blender
mkdir -p "$out"

shot() {
  adb exec-out screencap -p > "$out/$1.png"
  convert "$out/$1.png" -resize 1000x -quality 60 "$out/$1.jpg"
  # Logs are the only thing that can be read without signing in.
  echo "IMAGE-BEGIN $1"
  base64 -w 200 "$out/$1.jpg"
  echo "IMAGE-END $1"
}
alive() { adb shell pidof "$package" > /dev/null; }
log=/sdcard/Download/Blender/blender-log.txt
in_log() { adb shell "grep -cE '$1' $log" 2> /dev/null | grep -qE '[1-9]'; }

# start <arguments after the script>: start Blender and wait until it draws.
start() {
  adb shell am force-stop "$package"; sleep 2
  adb shell rm -f "$log"
  adb shell "am start -n $package/.BlenderActivity --es args '--python /sdcard/Download/Blender/inside.py $*'"
  for i in $(seq 1 30); do
    sleep 10
    if ! alive; then echo "RESULT: not running after $((i * 10)) s"; return 1; fi
    if in_log 'TEST .* shading'; then echo "RESULT: interface ready after $((i * 10)) s"; sleep 30; return 0; fi
  done
  echo "RESULT: no interface after 300 s"
  shot nothing
  pid="$(adb shell pidof "$package")"
  echo "=== threads"; adb shell top -H -b -n 1 -p "$pid" | head -n 40
  echo "=== window"; adb shell dumpsys window | grep -iE 'mCurrentFocus|mFocusedApp'
  echo "=== stacks"; adb root > /dev/null; sleep 5; adb shell debuggerd -b "$pid" | grep -A 25 -E 'SDLThread|GPUWorker' | head -n 120
  adb shell cat "/proc/$pid/task/*/wchan" | head -c 3000; echo
  return 1
}

# input <steps>: use the virtual mouse and keyboard.
input() {
  echo "INPUT $*"
  python3 "$(dirname "$0")/input.py" "$@" > "$out/input.json"
  adb push -q "$out/input.json" /data/local/tmp/input.json > /dev/null
  adb shell uinput /data/local/tmp/input.json 2>&1 | head -n 5
}
messages() { adb shell "grep 'TEST' $log" | tail -n "+$((seen + 1))"; seen="$(adb shell "grep -c TEST $log" | tr -d '\r')"; }

adb shell getprop ro.product.cpu.abilist
adb shell wm size
adb install -r "$apk" || exit 1
adb shell appops set --uid "$package" MANAGE_EXTERNAL_STORAGE allow
adb shell settings put system accelerometer_rotation 0
adb shell mkdir -p /sdcard/Download/Blender
adb push -q "$(dirname "$0")/inside.py" /sdcard/Download/Blender/inside.py
adb logcat -c
adb logcat -v time > "$out/logcat.txt" &

# The system is still busy with its first start, which restarts applications.
sleep 60
adb shell setprop log.tag.blender.input DEBUG
seen=0
if start; then
  shot start; messages
  input center & pid=$!; sleep 14; shot pointer; wait "$pid"; messages
  input center orbit & pid=$!; sleep 16; shot orbit; wait "$pid"; messages
  for step in "late" "toolbar" "orbit" "pan" "grab" "wheel" "sidebar" "rename" "side"; do
    input center $step; messages
  done
  shot moved
  input center menu; shot menu; input escape; messages
  alive && echo "RESULT: still running after the input" || echo "RESULT: stopped during the input"
  adb shell cat "$log" | head -c 25000
  echo; echo "=== system"; grep -iE 'InputDispatcher|InputReader|InputManager|Pointer.?Capture|InputMethod.*Time|WindowManager.*ocus' "$out/logcat.txt" | grep -vE 'blender.input|multi_touch|Cannot release|Ignoring invalid|Reconfiguring|DisplayIdChanged' | cut -c1-260 | tail -n 150
  echo "=== input"; grep blender.input "$out/logcat.txt" | cut -c1-150 | head -n 1800
  echo "=== EEVEE"
  seen=0
  if [ -z "${SKIP_EEVEE:-}" ] && start -- --eevee; then
    for i in $(seq 1 90); do
      sleep 10
      alive || { echo "RESULT: stopped while rendering"; break; }
      in_log 'TEST .* render (done|failed)' && break
    done
    messages
    sleep 90
    shot eevee
    adb pull -q /sdcard/Download/Blender/eevee.png "$out/" > /dev/null && { convert "$out/eevee.png" "$out/render.jpg"; echo "IMAGE-BEGIN render"; base64 -w 200 "$out/render.jpg"; echo "IMAGE-END render"; }
    alive && echo "RESULT: still running at the end" || echo "RESULT: stopped at the end"
  fi
fi
adb shell ls -l /sdcard/Download/Blender
echo "=== blender-log.txt"; adb shell cat /sdcard/Download/Blender/blender-log.txt | tail -c 30000
echo "=== why activities were started again"; adb logcat -d -b events | grep -iE 'relaunch|config' | tail -n 20
echo "=== crash buffer"; adb logcat -d -b crash | tail -n 120
echo "=== names of the functions"
adb logcat -d -b crash | python3 "$(dirname "$0")/symbols.py" symbols/libblender.symbols.xz | head -n 40
echo "=== messages of Blender and errors"; pids="$(grep -oE "Start proc [0-9]+:$package" "$out/logcat.txt" | grep -oE '[0-9]+' | sort -u | tr '\n' '|')"
grep -E "\( *(${pids%|})\)" "$out/logcat.txt" | grep -vE 'berberis|ALSOFT|GraphicsEnv' | head -n 300 | cut -c1-300
exit 0
