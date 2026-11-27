# Shipping IconPilot as a downloadable Mac app

IconPilot is **not sandboxed** (it must write Finder icons on other apps), so it **cannot** ship on the Mac App Store. Ship it as a **direct download** (DMG/ZIP) signed with a **Developer ID** certificate and **notarized** by Apple — the same path Replacicon uses.

## What you need

1. An [Apple Developer Program](https://developer.apple.com/programs/) membership ($99/year)
2. Xcode signed into that team
3. A place to host the file (GitHub Releases, your site, Gumroad, etc.)

## One-time setup

1. Open [developer.apple.com/account](https://developer.apple.com/account) → **Certificates, Identifiers & Profiles**
2. Create a **Developer ID Application** certificate (Account Holder role required)
3. In Xcode → **Settings → Accounts**, add your Apple ID and download certificates
4. Select the **IconPilot** target → **Signing & Capabilities**
   - Team: your developer team
   - Signing Certificate: **Developer ID Application** (for Release archives)
   - Hardened Runtime: **ON** (already enabled in the project)

## Build a release people can download

### In Xcode (easiest)

1. Scheme **IconPilot** → destination **Any Mac** (or My Mac)
2. **Product → Archive**
3. Organizer → select the archive → **Distribute App**
4. Choose **Direct Distribution** (Developer ID + notarize)
5. Follow the prompts until you get a notarized `IconPilot.app`

### Package a DMG

```bash
# Put the exported app somewhere, e.g. ~/Desktop/IconPilotDist/IconPilot.app
mkdir -p ~/Desktop/IconPilotDist
# (copy the notarized IconPilot.app into that folder)

hdiutil create \
  -volname "IconPilot" \
  -srcfolder ~/Desktop/IconPilotDist \
  -ov -format UDZO \
  ~/Desktop/IconPilot-1.0.dmg
```

Optional: notarize the DMG too (recommended for Gatekeeper friendliness):

```bash
# One-time: store credentials (app-specific password from appleid.apple.com)
xcrun notarytool store-credentials "AC_PASSWORD" \
  --apple-id "YOU@EMAIL" \
  --team-id "YOURTEAMID" \
  --password "app-specific-password"

xcrun notarytool submit ~/Desktop/IconPilot-1.0.dmg \
  --keychain-profile "AC_PASSWORD" \
  --wait

xcrun stapler staple ~/Desktop/IconPilot-1.0.dmg
```

## Host the download

Good options:

| Host | Notes |
|------|--------|
| **GitHub Releases** | Free, versioned, easy |
| **Origin / your site** | Attach the DMG next to the repo |
| **Gumroad / Lemon Squeezy** | If you want to charge (Replacicon-style) |

Users download the DMG → open it → drag **IconPilot** to **Applications**.

## First-run notes for users

Tell them in your download page / README:

1. macOS 14+
2. On first launch, allow the app (Gatekeeper) if prompted
3. Grant **Full Disk Access** (System Settings → Privacy & Security) so icons can be written
4. Add their own free key from [macosicons.com/developers](https://macosicons.com/developers) — **do not** bake a shared API key into the app ([API terms](https://macosicons.com/developers))

## Quick Gatekeeper test (before you publish)

On a Mac that didn’t build the app:

```bash
# Simulate a downloaded file
xattr -w com.apple.quarantine "0081;00000000;Safari;..." ~/Downloads/IconPilot-1.0.dmg
open ~/Downloads/IconPilot-1.0.dmg
```

Or download the DMG through a browser, then open it. It should launch without “unidentified developer” blocks once notarized.

## Version bumps

Before each release, bump in Xcode target **General**:

- **Version** (Marketing) — e.g. `1.0.0`
- **Build** — increment every archive

## Why not the Mac App Store?

App Store apps are sandboxed. Sandboxing blocks writing custom Finder icons onto arbitrary apps in `/Applications`, which is IconPilot’s core feature.
