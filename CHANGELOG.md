# Changelog

## Unreleased

- Added dual-origin distribution: signed launchers embed a primary origin plus repeatable fallbacks, and the release workflow now publishes to GitHub Pages (the VPS channel is retained in `deployment/` but disabled).
- Added a GitHub Pages deployment job that publishes the same signed release at `biszdevelopers.github.io/dx-installer` at no cost.
- Added a Pages release smoke check and documented the one-time Pages setup.
- Made TUI tests independent of the host locale and time zone.
- Added a Swift and Swift Package Manager catalog entry and a Swift profile for Apple Silicon macOS.
- Initial implementation of the temporary DX bootstrap client and static distribution layout.
