## Fixes since 1.2

These are not in the 1.2 download yet.

- **Undo** finishes the change it started. Pressing ⌘Z again while an undo is still applying no longer pops a second history entry or leaves an icon half-restored.
- **Icon previews** show an image when macOSicons provides only an ICNS file. Those cells used to spin even though Apply could still use the file. Color filters use the same image.
- **Several apps selected.** Choosing a replacement updates every selected app, including from the detail pane and in Dock preview.
- **Restore** uses the icon you saved. If that icon is no longer in the search results, Veneer reports the failure instead of applying a different one.
- **Backups** keep a separate icon file for each app, even when two apps share a name or bundle id. Backups exported from 1.2 still import.
