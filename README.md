# IconPilot

Native macOS app for finding and replacing application icons — inspired by [Replacicon](https://replacicon.app/).

IconPilot scans the apps on your Mac, searches [macosicons.com](https://macosicons.com/) for alternate icons, and applies your pick with one click. You can also import your own `.icns` / `.png` files and restore originals anytime.

## Requirements

- macOS 14 Sonoma or later
- Xcode 15+ (to build)
- A free [macOSicons API key](https://macosicons.com/developers)

## Features

- **App scanner** — `/Applications`, `~/Applications`, `/System/Applications`, plus optional extra folders
- **Dock filter** — focus on apps pinned in your Dock
- **Icon search** — query macosicons.com for community replacements (with creator attribution)
- **One-click apply** — uses `NSWorkspace.setIcon` (same approach as Finder Get Info)
- **Import** — drop in your own icon files
- **Restore** — clear a custom icon and return to the app’s original
- **Re-apply all** — push saved customizations back after app updates
- **Hide apps** — declutter the sidebar for apps you don’t care about

## Open & run

```bash
open IconPilot.xcodeproj
```

In Xcode: select the **IconPilot** scheme → **My Mac** → Run (`⌘R`).

On first launch:

1. Open **IconPilot → Settings…** (`⌘,`)
2. Paste your macosicons.com API key and save
3. Pick an app in the sidebar and click a replacement icon

If applying an icon fails, grant **Full Disk Access** to IconPilot in  
**System Settings → Privacy & Security**.

## How icon replacement works

macOS stores a custom icon as Finder metadata on the `.app` bundle. IconPilot calls:

```swift
NSWorkspace.shared.setIcon(image, forFile: appPath, options: [])
```

Passing `nil` restores the default. App updates often wipe that metadata, so use **Re-apply All** (toolbar) after updates. A future release can add a background watcher like Replacicon’s helper.

## Project layout

```
IconPilot/
├── IconPilot.xcodeproj
├── README.md
└── IconPilot/
    ├── IconPilotApp.swift
    ├── Models/
    ├── Services/
    ├── ViewModels/
    ├── Views/
    ├── Assets.xcassets
    └── IconPilot.entitlements
```

## Ship a downloadable app

IconPilot can’t go on the Mac App Store (it must stay unsandboxed). Ship a **Developer ID–signed, notarized DMG** for direct download.

See **[DISTRIBUTION.md](./DISTRIBUTION.md)** for the full checklist (Apple Developer account → Archive → notarize → DMG → host).

Per [macOSicons API terms](https://macosicons.com/developers): keep creator attribution, don’t embed a shared API key in a public binary (each user should use their own key), and don’t resell the icon library.

## License

MIT
