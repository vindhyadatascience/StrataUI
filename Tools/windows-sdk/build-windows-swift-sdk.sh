#!/usr/bin/env bash
set -euo pipefail

# Builds a StrataUI Windows SE-0387 v4 Swift cross-compilation SDK (.artifactbundle.tar.gz)
# supporting both x86_64-unknown-windows-msvc and aarch64-unknown-windows-msvc.
#
# Usage:
#   Tools/windows-sdk/build-windows-swift-sdk.sh [--out dist/windows-sdk] [--swift-version 6.4.4] [--resources <dir>]

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT_DIR="${1:-$REPO_ROOT/dist/windows-sdk}"
SWIFT_VERSION="${STRATA_SWIFT_VERSION:-6.4.4}"
RESOURCES_DIR="${STRATA_WINDOWS_SWIFT_RESOURCES:-}"

ARGS=(sdk build-windows-sdk --out "$OUT_DIR" --swift-version "$SWIFT_VERSION")
if [ -n "$RESOURCES_DIR" ]; then
  ARGS+=(--resources "$RESOURCES_DIR")
fi

swift run --package-path "$REPO_ROOT" strata "${ARGS[@]}"

BUNDLE_DIR="$OUT_DIR/strata-windows-swift-sdk.artifactbundle"
ARCHIVE="$OUT_DIR/strata-windows-swift-sdk.artifactbundle.tar.gz"
tar -C "$OUT_DIR" -czf "$ARCHIVE" "strata-windows-swift-sdk.artifactbundle"
echo "==> Created Windows Swift SDK archive: $ARCHIVE"
if command -v shasum >/dev/null 2>&1; then
  shasum -a 256 "$ARCHIVE"
elif command -v sha256sum >/dev/null 2>&1; then
  sha256sum "$ARCHIVE"
fi
