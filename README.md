# Veneer

<p align="center">
  <img src="docs/veneer-icon.png" width="128" alt="Veneer" />
</p>

<p align="center">
  <strong>A new finish for your Mac.</strong><br />
  Browse installed apps, find better icons, and apply them in one click.
</p>

<p align="center">
  <img src="docs/veneer-promo-screenshot.jpg" width="900" alt="Veneer app screenshot" />
</p>

Native SwiftUI for macOS 14+. Inspired by [Replacicon](https://replacicon.app/), powered by [macosicons.com](https://macosicons.com/).

---

## What Veneer does

Your Dock should feel intentional. Veneer scans what’s installed, searches thousands of community replacements, and writes a custom Finder icon so the Dock, Launchpad, and Get Info all match.

| | |
| --- | --- |
| **Scan** | `/Applications`, `~/Applications`, `/System/Applications`, plus folders you add |
| **Filter** | All apps, Dock only, customized, or hidden |
| **Search** | macosicons.com with your own API key |
| **Apply** | One click — Finder custom icon + Dock refresh |
| **Import** | Your own `.icns` / `.png` |
| **Restore** | Back to the original anytime |
| **Re-apply** | Push saved picks again after app updates |

---

## Quick start

```bash
git clone https://github.com/nuhrds01-cmd/IconPilot.git
cd IconPilot
open Veneer.xcodeproj
```

1. Scheme **Veneer** → **My Mac** → ▶ Run  
2. **Veneer → Settings…** (`⌘,`) → paste a free [macOSicons API key](https://macosicons.com/developers)  
3. Pick an app → click a replacement icon  

**Permissions:** grant **Full Disk Access** to Veneer (System Settings → Privacy & Security) so it can write icons under `/Applications`.

---

## Look & feel

Veneer’s UI follows the mark: midnight charcoal, brushed silver hairlines, and royal glass-blue accents — built for macOS dark mode (Tahoe / Golden Gate era) with standard materials so it still feels at home next to system apps.

---

## Requirements

- macOS 14 Sonoma or newer  
- Xcode 15+ to build  
- Free [macosicons.com](https://macosicons.com/developers) API key (use your own — don’t ship a shared key)

---

## How it works

```swift
NSWorkspace.shared.setIcon(image, forFile: appPath, options: [])
```

That’s the same path as Finder’s Get Info icon swap. App updates often clear custom icons — use **Re-apply All** afterward. Quit Chromium/Electron apps so the Dock can show the new tile.

---

## Project layout

```
IconPilot/                   # GitHub repo name (legacy)
├── Veneer.xcodeproj
├── README.md
├── DISTRIBUTION.md
├── docs/
│   ├── veneer-icon.png
│   └── veneer-promo-screenshot.jpg
└── Veneer/
    ├── VeneerApp.swift
    ├── Theme.swift
    ├── Models/
    ├── Services/
    ├── ViewModels/
    ├── Views/
    ├── Assets.xcassets
    └── Veneer.entitlements
```

---

## Ship a download

Veneer is **unsandboxed** (required to write other apps’ icons), so it isn’t Mac App Store material. Ship a **Developer ID–signed, notarized** DMG — see [DISTRIBUTION.md](./DISTRIBUTION.md).

For personal use, build in Xcode and drag `Veneer.app` into `/Applications`.

---

## License & attribution

MIT for the app code.

Icons from macosicons.com remain property of their creators. Keep attribution, don’t resell the library, and follow the [macOSicons API terms](https://macosicons.com/developers).
