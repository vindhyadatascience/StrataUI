#!/bin/bash
# Packages a new app as a .deb and an AppImage, and opens each on an Ubuntu that has neither Swift nor GTK.
# Needs Swift and Docker, on Linux or a Mac.
#
#   Tests/LinuxPackages/test.sh <x86_64|arm64> <empty folder>
#   Tests/LinuxPackages/test.sh <x86_64|arm64> <the same folder> open    # only opens what is there
set -euo pipefail
arch=$1
mkdir -p "$2"
work=$(cd "$2" && pwd)
repo=$(cd "$(dirname "$0")/../.." && pwd)
platform=linux/$([ "$arch" = arm64 ] && echo arm64 || echo amd64)

if [ "${3:-}" != open ]; then
    cd "$repo"
    swift build --product tepui
    tepui=$(swift build --show-bin-path)/tepui
    "$tepui" init "Packaged App" --dir "$work/app" --tepui-path "$repo"
    cd "$work/app"
    for format in deb appimage; do
        "$tepui" package --target linux --arch "$arch" --format $format -c release --container swift:6.4.2-noble \
            --product PackagedApp --app-name PackagedApp --bundle-id org.example.packaged --version 1.2.3 --out "$work/dist"
    done
    mkdir -p "$work/packages"
    mv "$work"/dist/*.deb "$work"/dist/*.AppImage "$work/packages/"
    ls -l "$work/packages"
fi

# Each in a container of its own, so that what the .deb installs doesn't help the AppImage.
open_in_ubuntu() {
    docker run --rm --platform "$platform" -v "$work/packages:/packages" ubuntu:24.04 bash -euo pipefail -c '
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -q >/dev/null
        apt-get install -qy --no-install-recommends xvfb xauth >/dev/null
        ! command -v swift
        '"$2"'
        export GSK_RENDERER=cairo TEPUI_AUTO_EXIT_MS=1500 TEPUI_AUTO_SCREENSHOT_PATH=/packages/'"$1"'.png
        timeout 60 xvfb-run -a $app 2>&1 | tee /tmp/log
        ! grep "Failed to load icon" /tmp/log
        test -s /packages/'"$1"'.png'
    echo "ok    the $1 opens a window"
}
open_in_ubuntu deb 'apt-get install -qy --no-install-recommends /packages/*.deb >/dev/null
        dpkg -s packagedapp | grep -x "Version: 1.2.3"
        app=packagedapp' & deb=$!
# What an AppImage leaves to the system is what every desktop has. Nothing else may be missing, GTK for one.
# Without FUSE, which a container does not have, it is unpacked first.
open_in_ubuntu AppImage 'apt-get install -qy --no-install-recommends libx11-6 libx11-xcb1 libxcb1 libwayland-client0 \
            libfontconfig1 libfreetype6 libharfbuzz0b libfribidi0 libthai0 libgl1 libegl1 >/dev/null
        ! ls /usr/lib/*/libgtk-4.so.1 2>/dev/null
        chmod +x /packages/*.AppImage
        app="$(echo /packages/*.AppImage) --appimage-extract-and-run"' & appimage=$!
failed=0
wait $deb || { echo "FAIL  the deb"; failed=1; }
wait $appimage || { echo "FAIL  the AppImage"; failed=1; }
exit $failed
