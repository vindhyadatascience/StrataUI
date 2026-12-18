#!/usr/bin/env bash
set -euo pipefail

# Cross-compiles a StrataUI Swift product for Android using the official Swift 6.4 Android SDK,
# stages the compiled library and Swift Android runtime .so files into Gradle's jniLibs/<abi>/,
# and optionally runs Gradle to assemble the Android AAR.

PRODUCT="StrataAndroid"
ABIS="arm64-v8a"
CONFIGURATION="release"
RUN_GRADLE=true

while [[ $# -gt 0 ]]; do
  case "$1" in
    --product)
      PRODUCT="$2"
      shift 2
      ;;
    --abis)
      ABIS="$2"
      shift 2
      ;;
    --configuration)
      CONFIGURATION="$2"
      shift 2
      ;;
    --skip-gradle)
      RUN_GRADLE=false
      shift
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ANDROID_MODULE="$REPO_ROOT/Sources/StrataAndroid/Android"

IFS=',' read -r -a ABI_LIST <<< "$ABIS"

for ABI in "${ABI_LIST[@]}"; do
  case "$ABI" in
    arm64-v8a)
      SWIFT_SDK="aarch64-unknown-linux-android28"
      ;;
    x86_64)
      SWIFT_SDK="x86_64-unknown-linux-android28"
      ;;
    *)
      echo "Unsupported ABI: $ABI (expected arm64-v8a or x86_64)" >&2
      exit 1
      ;;
  esac

  echo "==> Cross-compiling $PRODUCT for $ABI ($SWIFT_SDK, $CONFIGURATION)..."
  swift build --package-path "$REPO_ROOT" \
    --swift-sdk "$SWIFT_SDK" \
    -c "$CONFIGURATION" \
    --product "$PRODUCT"

  BIN_PATH="$(swift build --package-path "$REPO_ROOT" \
    --swift-sdk "$SWIFT_SDK" \
    -c "$CONFIGURATION" \
    --show-bin-path)"

  JNI_DIR="$ANDROID_MODULE/src/main/jniLibs/$ABI"
  mkdir -p "$JNI_DIR"

  # Copy any dynamic libraries emitted by the Swift product
  find "$BIN_PATH" -maxdepth 1 -name "lib*.so" -exec cp -f {} "$JNI_DIR/" \;

  echo "==> Staged Swift libraries into $JNI_DIR"
done

if [[ "$RUN_GRADLE" == true ]]; then
  echo "==> Assembling Android AAR via Gradle..."
  gradle -p "$ANDROID_MODULE" assembleRelease --stacktrace
  echo "==> AAR outputs:"
  ls -la "$ANDROID_MODULE/build/outputs/aar/" || true
fi
