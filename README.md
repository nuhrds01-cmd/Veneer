<div align="center">

<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/social-preview.jpg" width="100%" alt="Veneer 1.2 — A new finish for your Dock">

# Veneer

**Swap the one icon that bugs you, or give your whole Dock a new look.**

Try icons side by side, compare them with your current Dock, and save a look you can switch back to.

### [↓ Download Veneer for Mac](https://github.com/nuhrds01-cmd/Veneer/releases/download/v1.2.0/Veneer-1.2.0.dmg)

Free and open source · macOS 14 or later · Apple silicon and Intel

[What’s new in 1.2](https://github.com/nuhrds01-cmd/Veneer/releases/tag/v1.2.0) · [Fixes since 1.2](docs/release-notes-unreleased.md) · [Installation help](#install-veneer) · [Download ZIP](https://github.com/nuhrds01-cmd/Veneer/releases/download/v1.2.0/Veneer-1.2.0.app.zip)

</div>

## See the whole Dock before you commit

A great icon can look out of place next to the apps you use every day. Turn on **Dock preview**, pick a replacement, then select another app. Your first pick stays in the preview while you try the next one.

![Veneer showing the Workbench icon staged beside nine other Dock icons](https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/screenshot.png)

<p align="center"><sub>Veneer 1.2 with sample results. The blue outline marks the staged icon.</sub></p>

| Find a match | Compare your picks | Keep your favorites |
| --- | --- | --- |
| Search by app or creator. Filter by color, or right-click an icon to find similar colors. | Toggle **Before** to see your current Dock. Click a staged icon to drop it from the preview. | Apply the set together and save a profile. Switch between a colorful weekend Dock and a quieter work setup. |

> **Just want to change one icon?** Leave preview off and click a search result to apply it immediately. Press **⌘Z** to undo your last change.

## Install Veneer

1. [Download the DMG](https://github.com/nuhrds01-cmd/Veneer/releases/download/v1.2.0/Veneer-1.2.0.dmg), open it, and drag **Veneer** into **Applications**.
2. Open Veneer and select an app in the sidebar. The current build is ad hoc signed and unnotarized. If macOS blocks it, review the prompt in **System Settings → Privacy & Security**.
3. Choose how you’d like to start.

| Already have an icon? | Want to browse? |
| --- | --- |
| Choose **Import…** and pick a PNG or ICNS file. Imports apply directly and work without an API key. | Get a free [macOSicons API key](https://macosicons.com/developers), paste it into **Settings** (⌘,), then turn on **Dock preview** to try community designs. |

Save your work in the app you’re customizing. Veneer may ask it to quit when applying a change.

## Give Terminal a new look, too

<table><tr><td>

<img src="https://raw.githubusercontent.com/nuhrds01-cmd/Veneer/3f5319c67aed8728442909b0ec6ed7ebcb927cfe/assets/launcher.png" alt="Terminal selected in Veneer with a lock badge and a protected app explanation">

**A lock means macOS protects the original app.** Choose an icon and Veneer creates a custom launcher. Click **Show in Finder**, then drag the launcher to your Dock.

The original app may appear separately while running. **Remove Launcher** moves the launcher to the Trash.

</td></tr></table>

## Keep your setup after app updates

<table>
<tr><th width="50%">Spot missing icons</th><th width="50%">Restore them automatically</th></tr>
<tr><td valign="top">

<img src="assets/health.png" alt="Icon Health listing three icons with individual and batch repair buttons">

An update replaced your favorite icon? Open **Icon Health** to see what changed. Restore one icon or re-apply every pending change from the menu bar.

</td><td valign="top">

<img src="assets/settings.png" alt="Veneer Settings showing the three built-in designs and automatic icon restoration">

Turn on **Auto re-apply after app updates** to let Veneer handle repairs. While you’re here, try **Crafting Mat**, **Workbench**, or **Hand Plane** for Veneer itself.

</td></tr></table>

## Quick answers

<details>
<summary><b>How do I get the original icon back?</b></summary>

Select the app and click **Restore Original**. If you just made the change, press **⌘Z**. For protected apps, use **Remove Launcher**.

</details>

<details>
<summary><b>Why didn’t my icon change?</b></summary>

If macOS refused the change, check Veneer’s access in **System Settings → Privacy & Security → Full Disk Access**. If Finder shows the new icon but the Dock still shows the old one, fully quit the target app with **⌘Q**. Protected apps use a separate launcher in `~/Applications/Veneer Launchers`.

</details>

<details>
<summary><b>Can I take my setup to another Mac?</b></summary>

Use **Export Backup…** to save your customizations, profiles, favorites, and local icons. Choose **Import Backup…** on the other Mac.

</details>

<details>
<summary><b>How do I update Veneer?</b></summary>

Choose **Veneer → Check for Updates…** to compare your version with the latest stable [GitHub release](https://github.com/nuhrds01-cmd/Veneer/releases/latest).

</details>

## About Veneer

<table><tr><td width="42%"><img src="assets/about.png" alt="About Veneer with version, credits and update checker"></td><td>

**Created by [Stephen Castel](https://github.com/nuhrds01-cmd)**

Veneer is a native macOS app built with SwiftUI and released under the [MIT License](LICENSE).

Found a bug or have an idea? [Open an issue](https://github.com/nuhrds01-cmd/Veneer/issues/new). For icon problems, include the app name and your macOS version.

Community icons belong to their creators. Keep attribution intact and follow the [macOSicons terms](https://macosicons.com/developers).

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
