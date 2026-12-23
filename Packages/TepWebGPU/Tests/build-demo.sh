#!/bin/bash
# Makes the release APK that demo_test.py drives: build-demo.sh <arm64|x86_64>
set -euo pipefail
cd "$(dirname "$0")/.."
ROOT=$(cd ../.. && pwd)
case $1 in arm64) ./setup.sh android-aarch64 ;; *) ./setup.sh "android-$1" ;; esac
swift build --package-path "$ROOT" --product tepui
TEPUI="$(swift build --package-path "$ROOT" --show-bin-path)/tepui"
cd Demo
export TEPUI_KEYSTORE_PASSWORD=test-only-password
[ -f test.jks ] || keytool -genkeypair -keystore test.jks -storepass "$TEPUI_KEYSTORE_PASSWORD" -alias upload \
    -keyalg RSA -validity 30 -dname CN=Test
rm -rf dist
"$TEPUI" package --target android --arch "$1" --keystore test.jks
ls "$PWD"/dist/*.apk
