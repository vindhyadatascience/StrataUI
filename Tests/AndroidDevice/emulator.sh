#!/bin/bash
# Runs a command with an emulator of its own: emulator.sh <system image> <command...>
# such as emulator.sh "system-images;android-28;default;x86_64" python3 device_test.py app.apk
# The command finds the emulator's name in $ANDROID_SERIAL. Another port, such as PORT=5582, lets two run at the same time.
set -euo pipefail
IMAGE=$1; shift
TOOLS=$(ls -d "$ANDROID_HOME"/cmdline-tools/latest/bin "$ANDROID_HOME"/cmdline-tools/*/bin 2>/dev/null | head -1)
ADB="$ANDROID_HOME/platform-tools/adb"
export ANDROID_AVD_HOME; ANDROID_AVD_HOME=$(mktemp -d)
if [ ! -d "$ANDROID_HOME/$(tr ';' / <<<"$IMAGE")" ] || [ ! -x "$ANDROID_HOME/emulator/emulator" ]; then
    (yes || true) | "$TOOLS/sdkmanager" --install emulator platform-tools "$IMAGE" >/dev/null
fi
echo no | "$TOOLS/avdmanager" create avd --name tepui --package "$IMAGE" --device pixel_5 --path "$ANDROID_AVD_HOME/tepui.avd" >/dev/null
PORT=${PORT:-5580}
export ANDROID_SERIAL=emulator-$PORT
launch() {
    "$ANDROID_HOME/emulator/emulator" -avd tepui -port "$PORT" -no-window -no-audio -no-boot-anim -no-snapshot \
        -gpu swiftshader_indirect -memory 3072 -partition-size 4096 >"$ANDROID_AVD_HOME/log.txt" 2>&1 &
    EMULATOR=$!
}
launch
# adb waits for ever when the emulator stops answering, so every call gets a time limit.
adb() { timeout -k 5 "${LIMIT:-20}" "$ADB" -s $ANDROID_SERIAL "$@"; }
end() {
    adb emu kill >/dev/null 2>&1 || true
    for _ in $(seq 20); do kill -0 $EMULATOR 2>/dev/null || break; sleep 1; done
    kill -9 $EMULATOR 2>/dev/null || true
    wait $EMULATOR 2>/dev/null || true
}
stop() { end; rm -rf "$ANDROID_AVD_HOME"; }
trap stop EXIT
failed() { echo "$1"; tail -20 "$ANDROID_AVD_HOME/log.txt"; exit 1; }
booted() { [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; }
# Now and then one starts and never answers adb. Another one does.
launched=$SECONDS; launches=1
until booted; do
    kill -0 $EMULATOR 2>/dev/null || failed "The emulator ended"
    if [ $((SECONDS - launched)) -ge 240 ]; then
        [ $launches -lt 3 ] || failed "The emulator didn't start"
        echo "the emulator doesn't answer: starting it again"
        end
        launch
        launched=$SECONDS; launches=$((launches + 1))
    fi
    sleep 2
done
echo "the emulator started after $SECONDS s"
for try in 1 2 3; do
    LIMIT=60 adb shell 'input keyevent 82; settings put global window_animation_scale 0; settings put global transition_animation_scale 0; settings put global animator_duration_scale 0' && break
    [ $try -lt 3 ] || failed "The emulator doesn't answer"
    sleep 5
done
# "System UI isn't responding", which a slow machine causes, would cover the app.
LIMIT=60 adb shell settings put global hide_error_dialogs 1 || true
# The lock screen can come up after the system says that it has started.
locked() { LIMIT=60 adb shell 'wm dismiss-keyguard; sleep 1; dumpsys window' | grep -q mDreamingLockscreen=true; }
for _ in $(seq 20); do locked || break; sleep 2; done
# A new system is busy for a while after it says that it has started. Android 9's system bars then
# stopped answering for so long that the system ended them, and the touches of that time were lost.
busy() { LIMIT=60 adb shell cat /proc/loadavg | awk '{ exit !($1 > 4) }'; }
settling=$SECONDS
for _ in $(seq 36); do busy || break; sleep 5; done
echo "it settled after $((SECONDS - settling)) s more"
"$@"
