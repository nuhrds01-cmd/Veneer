<div align="center">

<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/main/assets/icon.png" alt="Veneer App Icon" width="128" height="128" />

# Veneer

**Find, change, and replace app icons on macOS.**

A new finish for your Mac — browse what’s installed, pick a better icon, and apply it in one click.

![macOS 14+](https://img.shields.io/badge/macOS-14.0%2B-000000?style=flat-square&logo=apple&logoColor=white)
![SwiftUI](https://img.shields.io/badge/SwiftUI-Native-1D63ED?style=flat-square&logo=swift&logoColor=white)
![Version](https://img.shields.io/badge/version-1.1.0-1D63ED?style=flat-square)
![License: MIT](https://img.shields.io/badge/License-MIT-silver?style=flat-square)

<br />

<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/main/assets/screenshot.png" alt="Veneer browsing replacement icons" width="820" />

</div>

---

Sometimes Dock icons feel stuck in another era. Sometimes you just want a look that matches your taste. **Veneer** scans your Mac, searches thousands of community replacements from [macosicons.com](https://macosicons.com), and shows them all in one place — so you can go from *“that”* to *“this”* in a few clicks.

Native SwiftUI for macOS 14+.

## Why Veneer?

macOS has gotten sharper, but a lot of third-party icons haven’t. Veneer puts every installed app and thousands of alternatives side by side so you can refinish your Dock without Finder *Get Info* drag-and-drop gymnastics.

| Feature | What it does |
| :--- | :--- |
| **Explore** | Browse thousands of alternatives for hundreds of Mac apps via `macosicons.com` |
| **Find** | Search everything installed; filter by Dock, Dock bare, customized, pending, favorites, or hidden |
| **Apply** | One-click swap — sets the Finder custom icon and refreshes the Dock |
| **Batch** | ⌘-click multiple apps and apply one replacement to the whole set |
| **Profiles** | Save a Dock finish (Work / Dark / Minimal) and switch it back later |
| **Watch** | Detect cleared icons after app updates and auto re-apply (optional) |
| **Menu bar** | Quick re-apply, pending count, and jump back to the last app |
| **Backup** | Export/import a zip of customizations, profiles, and local icons |
| **Undo** | Step back through recent applies and restores (`⌘Z`) |
| **Dock sync** | Highlight bare Dock tiles and refinish them in one pass |
| **Import** | Drop in your own `.icns` or `.png` files and manage them alongside web picks |
| **Restore** | Revert back to original factory icons whenever you change your mind |
| **Re-apply** | Push saved picks again in one click after an app updates |

## Download

* **[Download the latest DMG from GitHub Releases](https://github.com/nuhrds01-cmd/Veneer/releases/latest)** · [All releases](https://github.com/nuhrds01-cmd/Veneer/releases)

Open the DMG and drag **Veneer** into `/Applications`.

> **Note:** This build isn’t notarized — if Gatekeeper blocks it on first launch, right-click **Veneer.app** and select **Open**. Afterward, grant **Full Disk Access** and add your free [macosicons.com API key](https://macosicons.com/developers) in **Settings**.

## What’s new in 1.2

- Turn on **Dock preview** to try replacements together, compare with the originals, and apply your picks in one batch.
- Search for any icon, filter by creator or color, and sort by downloads.
- Open **Icon Health** to check saved icons and retry failed repairs.
- Pick an icon for a protected app such as Terminal, then click **Show in Finder** and drag the launcher to the Dock. The original app can appear separately while running. **Remove Launcher** moves the launcher to the Trash.
- Use **Veneer → Check for Updates…** to find the latest stable GitHub release. **About Veneer** includes the version, credits, and support links.
- Icon changes refresh macOS app registration before the Dock reloads.

## What’s new in 1.1

Watch & auto re-apply · Profiles · Batch apply · Favorites & match confidence · Menu bar · Backup/export · Undo (`⌘Z`) · Refinish Dock

Full notes: [docs/release-notes-v1.1.0.md](docs/release-notes-v1.1.0.md)

<div align="center">
<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/main/assets/promo-dock.png" alt="Veneer refinishing the Dock" width="820" />
<br /><br />
<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/main/assets/promo-menubar.png" alt="Veneer menu bar quick actions" width="820" />
</div>

## FAQ

**Why does Veneer need Full Disk Access?**  
macOS blocks unsigned writes to other apps under `/Applications`. Full Disk Access lets Veneer set Finder custom icons the same way *Get Info* does.

**Do I need a macosicons.com API key?**  
Yes, to search community replacements. Keys are free — create one at [macosicons.com/developers](https://macosicons.com/developers), paste it in **Settings**, and it stays on your Mac (never baked into the app).

**My custom icon disappeared after an app update**  
Updates often clear custom icons. Veneer watches Applications folders and can **auto re-apply** (Settings → Watch & restore). You can also use **Apply Pending**, **Re-apply All**, or the menu bar item.

**I applied an icon but the Dock still shows the old one**  
Fully quit the app with `⌘Q` (especially Chromium/Electron apps), then look again. You can also try **Re-apply**.

**Gatekeeper says the developer can’t be verified**  
This DMG isn’t notarized yet. Right-click **Veneer.app** → **Open** → **Open**. After the first allow, it launches normally.

## Build from Source

```bash
git clone https://github.com/nuhrds01-cmd/Veneer.git
cd Veneer
open Veneer.xcodeproj
```

1. Select the **Veneer** scheme → **My Mac** → **▶ Run** (`⌘R`).
2. Open **Veneer → Settings…** (`⌘,`) and paste a free [macosicons.com API key](https://macosicons.com/developers).
3. Grant **Full Disk Access** to Veneer in **System Settings → Privacy & Security → Full Disk Access** so it can write custom icons under `/Applications`.
4. Pick an app and click a replacement.

## Built for Modern macOS

Veneer is a native Mac app tuned for dark mode — featuring midnight charcoal, brushed silver, and glass-blue accents designed to sit naturally on modern macOS while behaving like a fast, lightweight system utility.

* **Compatibility:** Requires macOS 14 Sonoma or newer. Runs natively on both Apple Silicon and Intel Macs.

## How It Works

Veneer uses the same native Cocoa mechanism as Finder’s *Get Info* icon swap:

```swift
NSWorkspace.shared.setIcon(image, forFile: appPath, options: [])
```

* **After App Updates:** Updates frequently overwrite custom icons. Leave **Auto re-apply** on, or use **Apply Pending** / **Re-apply All**.
* **Electron / Chromium Apps:** Fully quit Chromium- or Electron-based apps (`⌘Q`) so the Dock reloads and displays the updated tile.

## License & Attribution

* **App Code:** Licensed under the [MIT License](LICENSE).
* **Community Icons:** Icons fetched from [macosicons.com](https://macosicons.com) remain the property of their respective creators. Please keep attribution intact, do not resell the icon library, and adhere to the [macosicons.com API terms](https://macosicons.com/developers).
