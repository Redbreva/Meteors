#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
BUILD_DIR="${METEORS_BUILD_DIR:-$HOME/Developer/Builds/Meteors}"
mkdir -p "$BUILD_DIR"
swift test --scratch-path "$BUILD_DIR/.build" "$@"
