#!/bin/bash
# Runs a command with an emulator of its own: emulator.sh <system image> <command...>
# such as emulator.sh "system-images;android-28;default;x86_64" python3 device_test.py app.apk
# The command finds the emulator's name in $ANDROID_SERIAL.
set -euo pipefail
IMAGE=$1; shift
TOOLS=$(ls -d "$ANDROID_HOME"/cmdline-tools/latest/bin "$ANDROID_HOME"/cmdline-tools/*/bin 2>/dev/null | head -1)
ADB="$ANDROID_HOME/platform-tools/adb"
export ANDROID_AVD_HOME; ANDROID_AVD_HOME=$(mktemp -d)
if [ ! -d "$ANDROID_HOME/$(tr ';' / <<<"$IMAGE")" ] || [ ! -x "$ANDROID_HOME/emulator/emulator" ]; then
    (yes || true) | "$TOOLS/sdkmanager" --install emulator platform-tools "$IMAGE" >/dev/null
fi
echo no | "$TOOLS/avdmanager" create avd --name tepui --package "$IMAGE" --device pixel_5 --path "$ANDROID_AVD_HOME/tepui.avd" >/dev/null
export ANDROID_SERIAL=emulator-5580
"$ANDROID_HOME/emulator/emulator" -avd tepui -port 5580 -no-window -no-audio -no-boot-anim -no-snapshot \
    -gpu swiftshader_indirect -memory 3072 -partition-size 4096 >"$ANDROID_AVD_HOME/log.txt" 2>&1 &
EMULATOR=$!
trap '"$ADB" -s $ANDROID_SERIAL emu kill >/dev/null 2>&1 || kill $EMULATOR || true; wait $EMULATOR 2>/dev/null || true; rm -rf "$ANDROID_AVD_HOME"' EXIT
for _ in $(seq 150); do
    if [ "$("$ADB" -s $ANDROID_SERIAL shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; then break; fi
    kill -0 $EMULATOR 2>/dev/null || { tail -20 "$ANDROID_AVD_HOME/log.txt"; exit 1; }
    sleep 2
done
[ "$("$ADB" -s $ANDROID_SERIAL shell getprop sys.boot_completed | tr -d '\r')" = 1 ] || { echo "The emulator didn't start"; tail -20 "$ANDROID_AVD_HOME/log.txt"; exit 1; }
"$ADB" -s $ANDROID_SERIAL shell 'input keyevent 82; settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0'
"$@"
