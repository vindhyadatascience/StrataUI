#!/bin/bash
# Drives the test app and the demo of TepWebGPU on one device: all.sh <the test app's APK> <folder for screenshots>
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
FAILED=0
python3 "$ROOT/Tests/AndroidDevice/device_test.py" "$1" --out "$2" || FAILED=1
python3 "$ROOT/Packages/TepWebGPU/Tests/demo_test.py" "$ROOT"/Packages/TepWebGPU/Demo/dist/*.apk --out "$2/webgpu" || FAILED=1
exit $FAILED
