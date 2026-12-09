# Veneer 1.1.0

## What’s new

1. **Watch & auto re-apply** — Veneer notices when a saved custom icon was cleared (typical after an app update) and can restore it automatically.
2. **Profiles** — Save the current Dock finish and switch between named sets from the toolbar, Settings, or the menu bar.
3. **Batch apply** — ⌘-click several apps in the sidebar, then apply one replacement to all of them. **Apply Pending** restores every cleared icon in one pass.
4. **Better discovery** — Sort by favorites, pending, or known replacement counts; pin favorites; see name-match confidence on gallery tiles.
5. **Menu bar** — Status item with pending count, re-apply actions, last app, and profile switching.
6. **Backup / export** — Zip customizations, profiles, favorites, and local icon files for Mac migrations (toolbar **Backup** or Settings).
7. **Undo history** — Step back through recent applies and restores with **Undo** / `⌘Z`.
8. **Smart Dock sync** — Bare Dock apps are highlighted; **Refinish Dock** selects them for batch finishing.

## Notes

- Requires macOS 14+.
- Full Disk Access and a free [macosicons.com](https://macosicons.com/developers) API key are still required for search and writes under `/Applications`.
- Download URL for each remote pick is stored so re-apply does not depend on search ranking.
