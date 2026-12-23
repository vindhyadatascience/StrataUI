#!/bin/bash
# Downloads wgpu-native, checks it, and puts its headers where the package looks: setup.sh <platform>
set -euo pipefail
cd "$(dirname "$0")"
VERSION=v29.0.1.1
case ${1:-} in
    android-aarch64) SUM=721741f1b05a20c1738166bedf7a5efb2ba4b382da689526d3fc33de22bdd573 ;;
    android-x86_64) SUM=ef16fc0644bf0e308a39ac4516742da8e22d8c201d3a542cc5baf533d272c491 ;;
    linux-aarch64) SUM=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a ;;
    linux-x86_64) SUM=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a ;;
    macos-aarch64) SUM=a5797a37b1adf720bcd5dcffb291edbbd5b7b14be0a3874c28e6393a655a7a3e ;;
    macos-x86_64) SUM=8e2f7378548ddd0e2cf21e7d864dda46e953f0af724855a33778b85ead206d41 ;;
    *) echo "setup.sh <android|linux|macos>-<aarch64|x86_64>" >&2; exit 2 ;;
esac
OUT=.wgpu/$1
mkdir -p "$OUT"
curl -fsSL -o "$OUT.zip" "https://github.com/gfx-rs/wgpu-native/releases/download/$VERSION/wgpu-$1-release.zip"
echo "$SUM  $OUT.zip" | if command -v sha256sum >/dev/null; then sha256sum -c -; else shasum -a 256 -c -; fi
unzip -qo "$OUT.zip" -d "$OUT"
rm "$OUT.zip"
cp "$OUT"/include/webgpu/*.h Sources/CWebGPU/include/
# Linked into the app, so that there is no library to package.
rm -f "$OUT"/lib/libwgpu_native.so "$OUT"/lib/libwgpu_native.dylib
echo "export WGPU_LIB=$PWD/$OUT/lib"
