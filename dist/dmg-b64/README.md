# Veneer disk image source

Base64 shards of the macOS installer DMGs:

- `Veneer-1.1.dmg.b64.part-*` → **v1.1.0** (current)
- `Veneer-1.0.dmg.b64.part-*` → **v1.0.0** (kept for rebuild)

The **Publish Veneer DMG** GitHub Action concatenates the 1.1 parts, decodes them, and attaches `Veneer-1.1.dmg` to the [v1.1.0 release](https://github.com/nuhrds01-cmd/Veneer/releases/tag/v1.1.0).

Download the app from **Releases**, not from this folder.
