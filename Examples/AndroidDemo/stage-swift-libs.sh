#!/usr/bin/env bash
set -euo pipefail

# Cross-compiles TepApp for Android (API 28) and stages libTepApp.so plus the
# Swift 6.4 Android runtime libraries and NDK libc++_shared.so into
# Examples/AndroidDemo/app/src/main/jniLibs/<abi>/.
#
# Usage:
#   ./stage-swift-libs.sh                         # defaults to arm64-v8a (or TEPUI_ANDROID_ABIS)
#   ./stage-swift-libs.sh --abis "arm64-v8a x86_64"
#   TEPUI_ANDROID_ABIS="arm64-v8a x86_64" ./stage-swift-libs.sh

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SCRATCH_BASE="${TEPUI_ANDROID_SCRATCH:-/tmp/tepui-android-build}"
ABIS_RAW="${TEPUI_ANDROID_ABIS:-arm64-v8a}"

while [ $# -gt 0 ]; do
  case "$1" in
    --abis)
      shift
      ABIS_RAW="${1:-}"
      ;;
    --all)
      ABIS_RAW="arm64-v8a x86_64"
      ;;
    *)
      echo "ERROR: Unknown argument: $1" >&2
      echo "Usage: $0 [--abis \"arm64-v8a x86_64\"] [--all]" >&2
      exit 1
      ;;
  esac
  shift || true
done

# Auto-discover ANDROID_NDK_HOME when unset.
if [ -z "${ANDROID_NDK_HOME:-}" ]; then
  for root in \
    "${ANDROID_HOME:-}/ndk" \
    "${ANDROID_SDK_ROOT:-}/ndk" \
    "/opt/homebrew/share/android-commandlinetools/ndk" \
    "/usr/local/share/android-commandlinetools/ndk" \
    "$HOME/Library/Android/sdk/ndk" \
    "$HOME/Android/Sdk/ndk"; do
    if [ -d "$root" ]; then
      LATEST_NDK="$(ls -1 "$root" 2>/dev/null | sort -V | tail -n 1 || true)"
      if [ -n "$LATEST_NDK" ] && [ -d "$root/$LATEST_NDK" ]; then
        ANDROID_NDK_HOME="$root/$LATEST_NDK"
        export ANDROID_NDK_HOME
        break
      fi
    fi
  done
fi

if [ -z "${ANDROID_NDK_HOME:-}" ] || [ ! -d "$ANDROID_NDK_HOME" ]; then
  echo "ERROR: ANDROID_NDK_HOME must point to an installed Android NDK (r27+)." >&2
  exit 1
fi

SWIFT_CMD=(swift)
if command -v swiftly >/dev/null 2>&1 && [ -n "${TEPUI_SWIFT_TOOLCHAIN:-}" ]; then
  SWIFT_CMD=(swiftly run "+${TEPUI_SWIFT_TOOLCHAIN}" swift)
fi

stage_abi() {
  local abi="$1"
  local swift_sdk_id=""
  local swift_lib_dir_name=""
  local ndk_triple=""

  case "$abi" in
    arm64-v8a|arm64)
      abi="arm64-v8a"
      swift_sdk_id="${TEPUI_ANDROID_SWIFT_SDK:-aarch64-unknown-linux-android28}"
      swift_lib_dir_name="swift-aarch64"
      ndk_triple="aarch64-linux-android"
      ;;
    x86_64)
      swift_sdk_id="${TEPUI_ANDROID_X86_64_SWIFT_SDK:-x86_64-unknown-linux-android28}"
      swift_lib_dir_name="swift-x86_64"
      ndk_triple="x86_64-linux-android"
      ;;
    *)
      echo "ERROR: Unsupported Android ABI '$abi' (expected arm64-v8a or x86_64)." >&2
      exit 1
      ;;
  esac

  local scratch_path="${SCRATCH_BASE}-${abi}"
  local jni_out="$REPO_ROOT/Examples/AndroidDemo/app/src/main/jniLibs/$abi"

  echo "==> Building TepApp for $abi ($swift_sdk_id)..."
  "${SWIFT_CMD[@]}" build \
    --package-path "$REPO_ROOT" \
    --scratch-path "$scratch_path" \
    --swift-sdk "$swift_sdk_id" \
    --product TepApp

  local lib_tepui
  lib_tepui="$(find "$scratch_path" -name "libTepApp.so" | head -n 1)"
  if [ -z "$lib_tepui" ]; then
    echo "ERROR: libTepApp.so not found under $scratch_path" >&2
    exit 1
  fi

  local swift_sdk_root="${TEPUI_ANDROID_SDK_BUNDLE:-}"
  if [ -z "$swift_sdk_root" ]; then
    for candidate in \
      "$HOME/Library/org.swift.swiftpm/swift-sdks" \
      "$HOME/.swiftpm/swift-sdks"; do
      if [ -d "$candidate" ]; then
        local found
        found="$(find "$candidate" -type d -path "*/swift-android/swift-resources/usr/lib/${swift_lib_dir_name}/android" 2>/dev/null | head -n 1 || true)"
        if [ -n "$found" ]; then
          swift_sdk_root="$found"
          break
        fi
      fi
    done
  fi

  if [ -z "$swift_sdk_root" ] || [ ! -d "$swift_sdk_root" ]; then
    echo "ERROR: Could not locate Swift Android runtime .so directory for $abi (set TEPUI_ANDROID_SDK_BUNDLE)." >&2
    exit 1
  fi

  mkdir -p "$jni_out"
  rm -f "$jni_out"/*.so

  cp -f "$lib_tepui" "$jni_out/libTepApp.so"

  # Stage Swift Android runtime shared libraries (excluding test-only frameworks).
  for so in "$swift_sdk_root"/*.so; do
    [ -f "$so" ] || continue
    local base
    base="$(basename "$so")"
    case "$base" in
      libTesting*.so|libXCTest*.so|lib_Testing*.so) continue ;;
    esac
    cp -f "$so" "$jni_out/"
  done

  # Stage NDK libc++_shared.so required by Swift's Android runtime.
  local libcxx
  libcxx="$(find "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt" -path "*/sysroot/usr/lib/${ndk_triple}/libc++_shared.so" | head -n 1)"
  if [ -n "$libcxx" ]; then
    cp -f "$libcxx" "$jni_out/libc++_shared.so"
  fi

  echo "==> Staged $(ls -1 "$jni_out"/*.so | wc -l | tr -d ' ') $abi libraries into $jni_out"
}

for raw_abi in $(echo "$ABIS_RAW" | tr ',' ' '); do
  [ -n "$raw_abi" ] || continue
  stage_abi "$raw_abi"
done
