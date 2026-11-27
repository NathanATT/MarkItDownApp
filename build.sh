#!/bin/bash
# Builds MarkItDown.app into ./build. Usage: bash build.sh [--install]
#   --install  also copies the app into ~/Applications
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swift >/dev/null 2>&1; then
    echo "Swift isn't installed. Run:  xcode-select --install   then run this script again."
    exit 1
fi

echo "Building…"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/MarkItDownApp"

APP="build/MarkItDown.app"

# Quit any running copy first, otherwise it keeps running from the deleted bundle
# and opening the new build shows a second MarkItDown in the Dock.
if pgrep -x MarkItDown >/dev/null; then
    echo "Quitting the running MarkItDown…"
    osascript -e 'quit app id "local.markitdown.gui"' >/dev/null 2>&1 || true
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        pgrep -x MarkItDown >/dev/null || break
        sleep 0.5
    done
    pkill -x MarkItDown 2>/dev/null || true
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/MarkItDown"
cp Info.plist "$APP/Contents/Info.plist"
cp Resources/Eggy/*.png "$APP/Contents/Resources/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"   # regenerate with scripts/make-icon.swift
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Built $(pwd)/$APP"

if [[ "${1:-}" == "--install" ]]; then
    mkdir -p "$HOME/Applications"
    rm -rf "$HOME/Applications/MarkItDown.app"
    cp -R "$APP" "$HOME/Applications/"
    echo "Installed to ~/Applications/MarkItDown.app"
fi

if ! command -v markitdown >/dev/null 2>&1; then
    echo
    echo "Note: the markitdown command isn't on your PATH yet. Install it with one of:"
    echo "  uv tool install 'markitdown[all]'"
    echo "  pipx install 'markitdown[all]'"
fi
