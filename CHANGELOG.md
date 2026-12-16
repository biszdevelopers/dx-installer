# Changelog

## Unreleased

- Added dual-origin distribution: signed launchers embed a primary origin plus repeatable fallbacks, so one release works from both the VPS and GitHub Pages.
- Added a GitHub Pages deployment job that publishes the same signed release at `biszdevelopers.github.io/dx-installer` at no cost.
- Added a Pages release smoke check and documented the one-time Pages setup.
- Made TUI tests independent of the host locale and time zone.
- Added a Swift and Swift Package Manager catalog entry and a Swift profile for Apple Silicon macOS.
- Initial implementation of the temporary DX bootstrap client and static distribution layout.
