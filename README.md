<div align="center">

<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/social-preview.jpg" width="100%" alt="Veneer 1.2 — A new finish for your Dock">

# Veneer

Choose Mac app icons, preview them together, and save your favorite combinations.

[Download the DMG](https://github.com/nuhrds01-cmd/Veneer/releases/download/v1.2.0/Veneer-1.2.0.dmg) · [Release notes](https://github.com/nuhrds01-cmd/Veneer/releases/tag/v1.2.0) · [Report an issue](https://github.com/nuhrds01-cmd/Veneer/issues/new)

macOS 14+ · Apple silicon and Intel · SwiftUI · MIT

</div>

![Veneer’s Dock preview with Workbench staged and the three built-in designs shown as sample results](https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/screenshot.png)

*Screenshots show Veneer 1.2 with sample apps and icons. The gallery above uses Veneer’s own artwork.*

## Try a new look

| | |
|---|---|
| **Find an icon** | Select an app and search by name. Narrow the results by creator, category, color, or brightness. Sort by downloads or right-click a result to find similar colors. |
| **Preview your Dock** | Turn on **Dock preview** before picking an icon. Choose different replacements across apps, toggle **Before** to compare, then apply the set or discard it. With preview off, a click applies immediately. |
| **Make it yours** | Import PNG or ICNS files, mark favorite apps, or ⌘-click several apps to give them the same icon. Save a profile to switch back to a look later. |
| **Change your mind** | Press ⌘Z to undo a change. Use **Restore Original** to return an app to its factory icon. Export a backup before moving to another Mac. |

## Give Terminal a custom launcher

<table><tr><td>

<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/launcher.png" alt="Terminal selected in Veneer with the protected system app notice">

A lock marks protected apps. Choose an icon, click <b>Show in Finder</b>, and drag the new launcher from <code>~/Applications/Veneer Launchers</code> to the Dock. The original app stays intact and may appear separately while running. <b>Remove Launcher</b> moves the launcher to the Trash.

</td></tr></table>

## Keep your icons in place

<table>
<tr><th width="50%">Icon Health</th><th width="50%">Settings</th></tr>
<tr><td valign="top">

<img src="assets/health.png" alt="Icon Health with three saved icons ready to re-apply">

Check which apps still have custom icons, see missing apps and failed repairs, or re-apply pending icons together. The menu bar shortcut shows the pending count.

</td><td valign="top">

<img src="assets/settings.png" alt="Veneer’s three app icons, API key field and automatic re-apply setting">

Choose Crafting Mat, Workbench, or Hand Plane for Veneer itself. Enable automatic re-apply to restore icons cleared by app updates.

</td></tr></table>

## Get started

| Step | What to do |
|---|---|
| **Install** | Open the [DMG](https://github.com/nuhrds01-cmd/Veneer/releases/latest) and drag Veneer into Applications. The build is ad hoc signed and unnotarized. If macOS blocks launch, review the app in **System Settings → Privacy & Security**. |
| **Browse** | For community search, get a free [macOSicons API key](https://macosicons.com/developers) and enter it in **Settings** (⌘,). Local imports work without a key. |
| **Apply** | Save work in the target app first. Veneer may ask it to quit and refresh the Dock. If macOS refuses a write, check Full Disk Access for Veneer. Protected system apps use launchers. |
| **Update** | Choose **Veneer → Check for Updates…** to compare your version with the latest stable GitHub release. Download updates from the release page. |

## About Veneer

<table><tr><td width="46%"><img src="assets/about.png" alt="About Veneer with version, credits and update checker"></td><td>

**Created by [Stephen Castel](https://github.com/nuhrds01-cmd)**

Veneer is a native SwiftUI app for macOS. The source is available under the [MIT License](LICENSE). Community icons belong to their creators. Keep attribution intact and follow the [macOSicons terms](https://macosicons.com/developers).

</td></tr></table>

<details>
<summary><b>Social artwork</b></summary>

[Wide banner (1280 × 640)](https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/social-preview.jpg) · [Square post (1080 × 1080)](https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/social-square.png)

<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/social-square.png" width="420" alt="Square Veneer 1.2 artwork featuring the live Dock preview">

</details>

<details>
<summary><b>Build from source</b></summary>

```bash
git clone https://github.com/nuhrds01-cmd/Veneer.git
cd Veneer
open Veneer.xcodeproj
```

Select the Veneer scheme and My Mac, then press ⌘R.

</details>
