#!/bin/sh
# Runs the zero-dependency Swift linter (Scripts/lint.swift).
#
#   Scripts/lint.sh            # fail (exit 1) on any finding; used by `make lint`
#   Scripts/lint.sh --xcode    # Xcode build phase: report findings as warnings, never fail the build
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

if [ "${1:-}" = "--xcode" ]; then
    # Inside Xcode the environment points at the iOS SDK; the script needs the macOS one.
    # Style findings are reported as warnings and never block the build.
    unset SDKROOT
    xcrun --sdk macosx swift Scripts/lint.swift --xcode GlobeTime GlobeTimeTests GlobeTimeUITests || true
    exit 0
fi

exec swift Scripts/lint.swift "$@"
