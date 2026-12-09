# Veneer 1.0.0

Find, change, and replace app icons on macOS — browse what’s installed, pick a better icon, and apply it in one click.

<p align="center">
  <img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/main/assets/icon.png" alt="Veneer" width="96" />
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/main/assets/screenshot.png" alt="Veneer browsing replacement icons" width="820" />
</p>

## Download

**[Veneer-1.0.dmg](https://github.com/nuhrds01-cmd/Veneer/releases/download/v1.0.0/Veneer-1.0.dmg)** (~3 MB)

## Install

1. Download **Veneer-1.0.dmg** and open it
2. Drag **Veneer** into **Applications**
3. Launch Veneer — if Gatekeeper blocks it, right-click → **Open** (this build isn’t notarized yet)
4. Grant **Full Disk Access** (System Settings → Privacy & Security)
5. **Veneer → Settings…** (`⌘,`) → paste a free [macosicons.com API key](https://macosicons.com/developers)
6. Pick an app → click a replacement

Requires **macOS 14 Sonoma** or newer (Apple Silicon and Intel).

## Tips

- App updates can clear custom icons — use **Re-apply All** in the toolbar
- Fully quit Chromium/Electron apps (`⌘Q`) so the Dock shows the new tile
- Your API key stays on this Mac and is only sent to the macOSicons API

## What’s included

- Browse installed apps + search macosicons.com replacements
- One-click apply / restore / re-apply
- Import your own `.icns` / `.png`
- Native SwiftUI UI tuned for dark mode
