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
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/MarkItDown"
cp Info.plist "$APP/Contents/Info.plist"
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
