# IconPilot

<p align="center">
  <img src="IconPilot/Assets.xcassets/AppIcon.appiconset/icon_256x256.png" width="128" alt="IconPilot icon" />
</p>

**Find and replace Mac app icons** — scan what’s installed, browse alternatives from [macosicons.com](https://macosicons.com/), and apply a new Dock icon in one click.

Inspired by [Replacicon](https://replacicon.app/). Native SwiftUI for macOS 14+.

---

## Why IconPilot?

macOS app icons don’t always match. Some are stuck on legacy shapes; some clash with your Dock after a Big Sur–style redesign. IconPilot puts every installed app and thousands of community replacements in one place so you can fix that without Get Info drag-and-drop gymnastics.

| | |
| --- | --- |
| **Scan** | `/Applications`, `~/Applications`, `/System/Applications`, plus folders you add |
| **Filter** | All apps, Dock only, customized, or hidden |
| **Search** | macosicons.com via your own API key |
| **Apply** | One click — Finder custom icon + Dock refresh |
| **Import** | Your own `.icns` / `.png` |
| **Restore** | Back to the original anytime |
| **Re-apply** | Push saved picks again after app updates |

---

## Quick start

```bash
git clone https://github.com/nuhrds01-cmd/IconPilot.git
open IconPilot/IconPilot.xcodeproj
```

1. In Xcode: scheme **IconPilot** → **My Mac** → ▶ Run  
2. **IconPilot → Settings…** (`⌘,`) → paste a free [macOSicons API key](https://macosicons.com/developers)  
3. Pick an app → click a replacement icon  

**Permissions:** grant **Full Disk Access** to IconPilot (System Settings → Privacy & Security) so it can write icons under `/Applications`.

---

## Requirements

- macOS 14 Sonoma or newer (works through macOS Tahoe / Golden Gate)
- Xcode 15+ to build
- Free [macosicons.com](https://macosicons.com/developers) API key (each user should use their own — don’t ship a shared key)

---

## How it works

IconPilot uses the same mechanism as Finder’s Get Info icon swap:

```swift
NSWorkspace.shared.setIcon(image, forFile: appPath, options: [])
```

That stores a custom Finder icon on the `.app` bundle. App updates often clear it — use **Re-apply All** in the toolbar afterward. Chromium/Electron apps may need to be quit so the Dock can show the new tile.

---

## Project layout

```
IconPilot/
├── IconPilot.xcodeproj
├── README.md
├── DISTRIBUTION.md          # Developer ID + notarize + DMG
└── IconPilot/
    ├── IconPilotApp.swift
    ├── Theme.swift          # Dark-mode–friendly visual tokens
    ├── Models/
    ├── Services/            # Scan, Dock, search, apply, persistence
    ├── ViewModels/
    ├── Views/
    ├── Assets.xcassets
    └── IconPilot.entitlements
```

---

## Ship a download

IconPilot is **unsandboxed** (required to write other apps’ icons), so it isn’t Mac App Store material. Ship a **Developer ID–signed, notarized** DMG instead — see [DISTRIBUTION.md](./DISTRIBUTION.md).

For personal use, build in Xcode and drag `IconPilot.app` into `/Applications`.

---

## License & attribution

MIT for the app code.

Icons from macosicons.com remain property of their creators. Keep attribution, don’t resell the library, and follow the [macOSicons API terms](https://macosicons.com/developers).
