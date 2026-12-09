# Veneer 1.1.0

Find, change, and replace app icons on macOS — now with watch/re-apply, profiles, batch apply, backup, undo, and Dock sync.

<p align="center">
  <img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/main/assets/icon.png" alt="Veneer" width="96" />
</p>

<p align="center">
  <img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/main/assets/screenshot.png" alt="Veneer browsing replacement icons" width="820" />
</p>

## Download

**[Veneer-1.1.dmg](https://github.com/nuhrds01-cmd/Veneer/releases/download/v1.1.0/Veneer-1.1.dmg)** (~3.3 MB)

## Install

1. Download **Veneer-1.1.dmg** and open it
2. Drag **Veneer** into **Applications**
3. Launch Veneer — if Gatekeeper blocks it, right-click → **Open** (this build isn’t notarized yet)
4. Grant **Full Disk Access** (System Settings → Privacy & Security)
5. **Veneer → Settings…** (`⌘,`) → paste a free [macosicons.com API key](https://macosicons.com/developers)
6. Pick an app → click a replacement

Requires **macOS 14 Sonoma** or newer (Apple Silicon and Intel).

## What’s new in 1.1

1. **Watch & auto re-apply** — notices cleared icons after app updates and can restore them automatically
2. **Profiles** — save a Dock finish and switch sets from the toolbar, Settings, or menu bar
3. **Batch apply** — ⌘-click apps and apply one replacement to all; **Apply Pending** restores cleared icons
4. **Better discovery** — favorites, sort modes, replacement counts, name-match confidence
5. **Menu bar** — pending count, re-apply, last app, profiles
6. **Backup / export** — zip customizations, profiles, favorites, and local icons for Mac migrations
7. **Undo history** — step back through recent applies and restores (`⌘Z`)
8. **Smart Dock sync** — highlight bare Dock tiles; **Refinish Dock** selects them for batch finishing

## Tips

- App updates can clear custom icons — leave **Auto re-apply** on, or use **Apply Pending** / **Re-apply All**
- Fully quit Chromium/Electron apps (`⌘Q`) so the Dock shows the new tile
- Export a backup before migrating Macs
- Your API key stays on this Mac and is only sent to the macOSicons API
