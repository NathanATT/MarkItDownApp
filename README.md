# MarkItDown for Mac

A small native SwiftUI front-end for Microsoft's [MarkItDown](https://github.com/microsoft/markitdown).

- Drop files or whole folders onto the window (or press ⌘O)
- Paste a web address to convert a page
- Preview the Markdown, copy it (⇧⌘C) or Save As (⌘S)
- Optionally saves `name.md` next to each original (toolbar toggle / Settings). **This overwrites an existing .md with the same name.**
- Right-click a row to reveal in Finder, convert again or remove
- Themes: **Eggy** (default — Eggy's MarkItDown Machine 🐥🎩) or **Classic**, switchable in Settings (⌘,)

## Setup (once)

1. Install Apple's developer tools if you don't have them: `xcode-select --install`
2. Install MarkItDown itself:
   - `brew install uv && uv tool install 'markitdown[all]'`, or
   - `brew install pipx && pipx install 'markitdown[all]'`

## Build

```bash
cd /path/to/MarkItDownApp
bash build.sh --install
```

Then open **MarkItDown** from `~/Applications` (or `build/MarkItDown.app`).
Because it's signed locally rather than by a registered developer, the first launch may need right-click → **Open**.

If the app says it can't find `markitdown`, run `which markitdown` in Terminal and paste that path into **MarkItDown → Settings** (⌘,).
