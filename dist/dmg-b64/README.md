# Veneer disk image source

`Veneer-1.0.dmg.b64.part-*` are base64 shards of the macOS installer DMG.

The **Publish Veneer DMG** GitHub Action concatenates and decodes them, then attaches `Veneer-1.0.dmg` to the [v1.0.0 release](https://github.com/nuhrds01-cmd/Veneer/releases/tag/v1.0.0).

Download the app from **Releases**, not from this folder.
