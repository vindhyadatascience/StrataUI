#!/bin/bash
# Downloads wgpu-native, checks it, and makes the libraries that Package.swift links in Binaries/.
# setup.sh [platform …]: those that this computer can build for, or some of
#   linux-x86_64 linux-aarch64 android-x86_64 android-aarch64 windows-x86_64 apple (on a Mac)
set -euo pipefail
cd "$(dirname "$0")"
VERSION=29.0.1.1
sum() {
    case $1 in
    linux-x86_64) echo 95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a ;;
    linux-aarch64) echo 015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a ;;
    android-x86_64) echo ef16fc0644bf0e308a39ac4516742da8e22d8c201d3a542cc5baf533d272c491 ;;
    android-aarch64) echo 721741f1b05a20c1738166bedf7a5efb2ba4b382da689526d3fc33de22bdd573 ;;
    windows-x86_64-msvc) echo 7e67d7445c42aeb85e30f88930fd8d7d83ee769e3390aeb1ada75ebf3cf78132 ;;
    macos-aarch64) echo a5797a37b1adf720bcd5dcffb291edbbd5b7b14be0a3874c28e6393a655a7a3e ;;
    macos-x86_64) echo 8e2f7378548ddd0e2cf21e7d864dda46e953f0af724855a33778b85ead206d41 ;;
    ios-aarch64) echo e36c9913b9e5095a530fa9121c50b16a4e3dd020e1eebf601f2f47ce24d56941 ;;
    ios-aarch64-simulator) echo 750e706765bef3744313745194774d095c916fc21d2a0e7d4d7b0bc4d0c92789 ;;
    ios-x86_64-simulator) echo 94f67e1b268e8dd31b8e59b32f211ac469f09ed7950fceee52bd84f0623da3d9 ;;
    esac
}
get() {
    [ -d ".wgpu/$1" ] && return
    mkdir -p .wgpu
    curl -fsSL -o ".wgpu/$1.zip" "https://github.com/gfx-rs/wgpu-native/releases/download/v$VERSION/wgpu-$1-release.zip"
    echo "$(sum "$1")  .wgpu/$1.zip" | if command -v sha256sum >/dev/null; then sha256sum -c -; else shasum -a 256 -c -; fi
    unzip -qo ".wgpu/$1.zip" -d ".wgpu/$1.part"
    mv ".wgpu/$1.part" ".wgpu/$1"
    rm ".wgpu/$1.zip"
}

if [ $# = 0 ]; then
    if [ "$(uname)" = Darwin ]; then set -- apple android-aarch64 android-x86_64; else set -- "linux-$(uname -m)" android-aarch64 android-x86_64; fi
fi
BUNDLE=Binaries/wgpu.artifactbundle
for NAME in "$@"; do
    if [ "$NAME" = apple ]; then
        PARTS="macos-aarch64 macos-x86_64 ios-aarch64 ios-aarch64-simulator ios-x86_64-simulator"
        for PART in $PARTS; do get "$PART"; done
        mkdir -p .wgpu/macos .wgpu/simulator Binaries
        lipo -create .wgpu/macos-{aarch64,x86_64}/lib/libwgpu_native.a -output .wgpu/macos/libwgpu_native.a
        lipo -create .wgpu/ios-{aarch64,x86_64}-simulator/lib/libwgpu_native.a -output .wgpu/simulator/libwgpu_native.a
        rm -rf Binaries/wgpuApple.xcframework
        xcodebuild -create-xcframework -library .wgpu/macos/libwgpu_native.a -library .wgpu/ios-aarch64/lib/libwgpu_native.a \
            -library .wgpu/simulator/libwgpu_native.a -output Binaries/wgpuApple.xcframework
        continue
    fi
    PART=$NAME LIBRARY=libwgpu_native.a
    if [ "$NAME" = windows-x86_64 ]; then PART=windows-x86_64-msvc LIBRARY=wgpu_native.lib; fi
    get "$PART"
    mkdir -p "$BUNDLE/$NAME"
    cp ".wgpu/$PART/lib/$LIBRARY" "$BUNDLE/$NAME/"
done

[ -d "$BUNDLE" ] || exit 0
# The headers for Swift are in CWebGPU, but a bundle must have some.
mkdir -p "$BUNDLE/include"
echo "// The headers are in CWebGPU." > "$BUNDLE/include/wgpu_native_library.h"
echo 'module WGPUNativeLibrary { header "wgpu_native_library.h" }' > "$BUNDLE/include/module.modulemap"
VARIANTS=
for LIBRARY in "$BUNDLE"/*/*wgpu_native.*; do
    LIBRARY=${LIBRARY#"$BUNDLE"/}
    ARCH=${LIBRARY%%/*} ARCH=${ARCH#*-}
    case $LIBRARY in
    linux-*) TRIPLES="\"$ARCH-unknown-linux-gnu\"" ;;
    windows-*) TRIPLES="\"$ARCH-unknown-windows-msvc\"" ;;
    android-*) TRIPLES=$(for API in 28 29 30 31 32 33 34 35 36 37; do printf '%s"%s-unknown-linux-android%s"' "${SEPARATOR-}" "$ARCH" $API; SEPARATOR=,; done) ;;
    esac
    VARIANTS="$VARIANTS${VARIANTS:+,}{\"path\":\"$LIBRARY\",\"supportedTriples\":[$TRIPLES],\"staticLibraryMetadata\":{\"headerPaths\":[\"include\"],\"moduleMapPath\":\"include/module.modulemap\"}}"
done
echo "{\"schemaVersion\":\"1.0\",\"artifacts\":{\"wgpu\":{\"type\":\"staticLibrary\",\"version\":\"${VERSION%.*}\",\"variants\":[$VARIANTS]}}}" > "$BUNDLE/info.json"
