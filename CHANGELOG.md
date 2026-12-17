# Changelog

All notable changes to DX are documented here. DX uses [Semantic Versioning](https://semver.org/).
It is in alpha, so minor versions may include breaking changes until 1.0.

## 0.1.0-alpha.1 - 2026-12-17

First published pre-release.

### Added

- A temporary DX bootstrap client with a full-screen, mouse-clickable terminal interface, a line-oriented fallback, and a non-interactive `install --yes` mode.
- Environment detection for Windows, macOS, Linux distributions, and FreeBSD, including CPU architecture, package managers, existing tools, shell, and regional signals.
- A catalog of 221 tool manifests and 18 profiles covering version control, JavaScript and TypeScript, Java, C and C++, Python, Go, Rust, .NET, mobile, embedded, DevOps, data, and security tooling.
- Package-manager adapters for WinGet, Scoop, Chocolatey, Homebrew, MacPorts, APT, DNF, YUM, Pacman, Zypper, APK, FreeBSD `pkg`, Android SDK, and Espressif EIM.
- Exact-version npm, PyPI, Go module, and Cargo registry installers with temporary caches.
- Digest-pinned direct archive installers (ZIP, tar.gz, tar.xz, 7z) with bounded, traversal-safe extraction.
- Dependency resolution, duplicate removal, conflict detection, and dependency-first installation order.
- A reviewable plan with candidate versions, transaction previews, source and scope disclosure, and explicit approval before execution.
- User-level PATH and tool environment configuration that preserves existing settings and is idempotent.
- Post-install verification of versions and binary architecture, with honest partial and failed results.
- Source policies (automatic, official-only, official-first, mainland China, global), verified regional mirrors, registry overrides, and signed offline bundles.
- Signed release generation with Ed25519 signatures, per-target binary validation, and immutable version directories.
- `install.ps1` and `install.sh` launchers that verify the downloaded binary's SHA-256 and try each configured origin in order.
- GitHub Pages distribution at `https://biszdevelopers.github.io/dx-installer`, with free static hosting and no backend.
- A VitePress documentation site in `docs/`, themed from the application's own palette and using Noto Sans, built by a dedicated workflow and published with each Pages release.
- CI on Windows, macOS, and Linux for amd64 and arm64, plus disposable package-manager integration tests.

### Changed

- The VPS deployment channel is retained in `deployment/` but is no longer part of the release workflow; GitHub Pages is the active distribution channel.
- Releases can be signed with a persistent key when one is configured, or with an ephemeral key generated on the runner.

### Fixed

- Search paths were read before the process PATH was refreshed, so newly configured tool directories were missed.
- A three-second version probe marked healthy tools as broken under load; it now uses a ten-second bound.
- Bash on macOS wrote PATH entries to `.bashrc`, which login shells do not read; it now uses `.bash_profile`.
- Package-manager previews could run concurrently for the same manager, which is unsafe for lock-taking managers.
- The privilege wrapper assumed `sudo` existed; it now selects `sudo`, `doas`, or none.
- Windows previews invoked Scoop's `.cmd` shim without `cmd.exe`, so they always failed.
- Inventory command timeouts lost their underlying cause.
- Archives with legitimate leading `./` entries were rejected.
- The VPS smoke check rejected the FreeBSD artifact listed in the release metadata.
- The pre-install inventory refresh aborted on a 45-second deadline; it now allows five minutes and retries once.
- Several TUI tests depended on the host locale and time zone.
- Package-manager paths were shortened using the host separator instead of the inventory platform.

### Removed

- Unused TUI view code and an unused detection helper.

[0.1.0-alpha.1]: https://github.com/biszdevelopers/dx-installer/releases/tag/v0.1.0-alpha.1
