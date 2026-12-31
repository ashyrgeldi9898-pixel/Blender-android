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

adb shell getprop ro.product.cpu.abilist
adb shell wm size
adb install -r "$apk" || exit 1
adb shell appops set --uid "$package" MANAGE_EXTERNAL_STORAGE allow
adb shell settings put system accelerometer_rotation 0
adb logcat -c
adb logcat -v time > "$out/logcat.txt" &
adb shell am start -W -n "$package/.BlenderActivity"

started=no
for i in $(seq 1 60); do
  sleep 10
  if ! alive; then echo "RESULT: not running after $((i * 10)) s"; break; fi
  if adb shell "grep -c 'Creating graphics pipeline' /sdcard/Download/Blender/blender-log.txt" 2> /dev/null | grep -qE '[1-9]'; then
    started=yes; echo "RESULT: drawing after $((i * 10)) s"; break
  fi
done
[ "$started" = yes ] && sleep 60
shot start
if alive; then
  # Close the splash screen, then open the context menu of the viewport and orbit.
  read -r w h < <(adb shell wm size | tail -n 1 | grep -oE '[0-9]+x[0-9]+' | tr 'x' ' ')
  [ "$w" -lt "$h" ] && { t=$w; w=$h; h=$t; }
  x=$((w * 35 / 100)); y=$((h * 30 / 100))
  adb shell input mouse tap $x $y; sleep 20
  shot click
  adb shell input keyboard keyevent KEYCODE_N; sleep 20
  shot sidebar
  adb shell input mouse draganddrop $((w / 3)) $((h / 2)) $((w / 2)) $((h / 2)) 1500; sleep 20
  shot drag
  alive && echo "RESULT: still running at the end" || echo "RESULT: stopped during the test"
fi
adb shell ls -l /sdcard/Download/Blender
echo "=== blender-log.txt"; adb shell cat /sdcard/Download/Blender/blender-log.txt | head -c 60000
echo "=== crash buffer"; adb logcat -d -b crash | tail -n 120
echo "=== messages of Blender and errors"; pids="$(grep -oE "Start proc [0-9]+:$package" "$out/logcat.txt" | grep -oE '[0-9]+' | sort -u | tr '\n' '|')"
grep -E "\( *(${pids%|})\)" "$out/logcat.txt" | head -n 400 | cut -c1-300
