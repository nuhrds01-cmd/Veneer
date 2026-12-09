# Veneer

<p align="center">
  <img src="docs/veneer-icon.png" width="140" alt="Veneer" />
</p>

<p align="center">
  <strong>Find, change, and replace app icons on macOS</strong>
</p>

<p align="center">
  A new finish for your Mac — browse what’s installed, pick a better icon,<br />
  and apply it in one click.
</p>

<p align="center">
  <img src="docs/veneer-promo-screenshot.jpg" width="920" alt="Veneer browsing replacement icons" />
</p>

Sometimes Dock icons feel stuck in another era. Sometimes you just want a look that matches your taste. Veneer scans your Mac, searches thousands of community replacements from [macosicons.com](https://macosicons.com/), and shows them all in one place — so you can go from “that” to “this” in a few clicks.

Native SwiftUI for macOS 14+.

---

## Why Veneer?

macOS has gotten sharper, but a lot of third-party icons haven’t. Veneer puts every installed app and thousands of alternatives side by side so you can refinish your Dock without Get Info drag-and-drop gymnastics.

| | |
| --- | --- |
| **Explore** | Thousands of alternatives for hundreds of Mac apps via macosicons.com |
| **Find** | Search everything installed; filter to Dock, customized, or hidden |
| **Apply** | One click — Finder custom icon + Dock refresh |
| **Import** | Drop in your own `.icns` / `.png` and manage them with the rest |
| **Restore** | Original icons back whenever you change your mind |
| **Re-apply** | Push saved picks again after an app updates |

---

## Download

[**Veneer-1.0.dmg**](https://github.com/nuhrds01-cmd/Veneer/releases/download/v1.0.0/Veneer-1.0.dmg) · [All releases](https://github.com/nuhrds01-cmd/Veneer/releases)

Open the DMG and drag **Veneer** into Applications. This build isn’t notarized — if Gatekeeper blocks it, right-click → **Open**. Then grant **Full Disk Access** and add your [macOSicons API key](https://macosicons.com/developers) in Settings.

---

## Quick start

```bash
git clone https://github.com/nuhrds01-cmd/Veneer.git
cd Veneer
open Veneer.xcodeproj
```

1. Scheme **Veneer** → **My Mac** → ▶ Run  
2. **Veneer → Settings…** (`⌘,`) → paste a free [macOSicons API key](https://macosicons.com/developers)  
3. Pick an app → click a replacement  

**Permissions:** grant **Full Disk Access** to Veneer (System Settings → Privacy & Security) so it can write icons under `/Applications`.

---

## Built for modern macOS

Veneer is a native Mac app — midnight charcoal, brushed silver, and glass-blue accents tuned for dark mode on Tahoe / Golden Gate–era macOS, while still behaving like a normal system utility.

Requires **macOS 14 Sonoma** or newer. Works on Apple Silicon and Intel.

---

## How it works

Veneer uses the same mechanism as Finder’s Get Info icon swap:

```swift
NSWorkspace.shared.setIcon(image, forFile: appPath, options: [])
```

App updates often clear custom icons — use **Re-apply All** in the toolbar afterward. Quit Chromium/Electron apps so the Dock can show the new tile.

---

## Ship a download

Veneer is **unsandboxed** (it must write other apps’ icons), so it isn’t Mac App Store material. Ship a **Developer ID–signed, notarized** DMG — see [DISTRIBUTION.md](./DISTRIBUTION.md).

For personal use, build in Xcode and drag `Veneer.app` into `/Applications`.

---

## License & attribution

MIT for the app code.

Icons from macosicons.com remain property of their creators. Keep attribution, don’t resell the library, and follow the [macOSicons API terms](https://macosicons.com/developers).
