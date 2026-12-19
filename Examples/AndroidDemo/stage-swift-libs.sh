#!/usr/bin/env bash
set -euo pipefail

# Cross-compiles StrataApp for ARM64 Android (API 28) and stages libStrataApp.so plus
# the Swift 6.4 Android runtime libraries into Examples/AndroidDemo/app/src/main/jniLibs/arm64-v8a/.

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRATCH_PATH="${STRATA_ANDROID_SCRATCH:-/tmp/strata-android-build}"
SWIFT_SDK_ID="${STRATA_ANDROID_SWIFT_SDK:-aarch64-unknown-linux-android28}"
JNI_OUT="$REPO_ROOT/Examples/AndroidDemo/app/src/main/jniLibs/arm64-v8a"

if [ -z "${ANDROID_NDK_HOME:-}" ]; then
  echo "ERROR: ANDROID_NDK_HOME must point to an installed Android NDK (r27+)." >&2
  exit 1
fi

SWIFT_CMD=(swift)
if command -v swiftly >/dev/null 2>&1 && [ -n "${STRATA_SWIFT_TOOLCHAIN:-}" ]; then
  SWIFT_CMD=(swiftly run "+${STRATA_SWIFT_TOOLCHAIN}" swift)
fi

echo "==> Building StrataApp for $SWIFT_SDK_ID (16 KB ELF page alignment)..."
"${SWIFT_CMD[@]}" build \
  --package-path "$REPO_ROOT" \
  --scratch-path "$SCRATCH_PATH" \
  --swift-sdk "$SWIFT_SDK_ID" \
  -Xlinker -z -Xlinker max-page-size=16384 \
  --product StrataApp

LIB_STRATA=$(find "$SCRATCH_PATH" -name "libStrataApp.so" | head -n 1)
if [ -z "$LIB_STRATA" ]; then
  echo "ERROR: libStrataApp.so not found under $SCRATCH_PATH" >&2
  exit 1
fi

SWIFT_SDK_ROOT="${STRATA_ANDROID_SDK_BUNDLE:-}"
if [ -z "$SWIFT_SDK_ROOT" ]; then
  for candidate in \
    "$HOME/Library/org.swift.swiftpm/swift-sdks" \
    "$HOME/.swiftpm/swift-sdks"; do
    if [ -d "$candidate" ]; then
      FOUND=$(find "$candidate" -type d -path "*/swift-android/swift-resources/usr/lib/swift-aarch64/android" 2>/dev/null | head -n 1 || true)
      if [ -n "$FOUND" ]; then
        SWIFT_SDK_ROOT="$FOUND"
        break
      fi
    fi
  done
fi

if [ -z "$SWIFT_SDK_ROOT" ] || [ ! -d "$SWIFT_SDK_ROOT" ]; then
  echo "ERROR: Could not locate Swift Android runtime .so directory (set STRATA_ANDROID_SDK_BUNDLE)." >&2
  exit 1
fi

mkdir -p "$JNI_OUT"
rm -f "$JNI_OUT"/*.so

cp -f "$LIB_STRATA" "$JNI_OUT/libStrataApp.so"

# Stage Swift Android runtime shared libraries (excluding test-only frameworks).
for so in "$SWIFT_SDK_ROOT"/*.so; do
  [ -f "$so" ] || continue
  base="$(basename "$so")"
  case "$base" in
    libTesting*.so|libXCTest*.so|lib_Testing*.so) continue ;;
  esac
  cp -f "$so" "$JNI_OUT/"
done

# Stage NDK libc++_shared.so required by Swift's Android runtime.
LIBCXX=$(find "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt" -path "*/sysroot/usr/lib/aarch64-linux-android/libc++_shared.so" | head -n 1)
if [ -n "$LIBCXX" ]; then
  cp -f "$LIBCXX" "$JNI_OUT/libc++_shared.so"
fi

echo "==> Staged $(ls -1 "$JNI_OUT"/*.so | wc -l | tr -d ' ') ARM64 libraries into $JNI_OUT"
