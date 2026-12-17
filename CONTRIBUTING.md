# Contributing

Use Go 1.26 or later. Keep tool-specific behavior in the tool manifest and keep command construction in typed adapters. Manifests must not include arbitrary commands, shell fragments, or unverified download URLs.

Before submitting a change, run:

```powershell
gofmt -w <changed-go-files>
go test ./...
go run ./cmd/catalog-check
```

Add or update focused tests with behavior changes. Do not claim platform support based only on cross-compilation. Installation support must be exercised against the named package manager and a disposable environment.

The `Package manager integration` workflow builds the client in each job and verifies Ninja installs through apt, dnf, yum, pacman, zypper, and apk in disposable Linux containers, plus FreeBSD `pkg` in a FreeBSD VM. It verifies SQLite through Chocolatey, 7-Zip through WinGet and Scoop on Windows amd64, and actionlint through Homebrew on macOS arm64. The Scoop job provisions its package manager only as a disposable CI fixture; DX itself never installs package managers. These are representative manager/tool pairs, not coverage of every declared mapping. Add an equivalent disposable-environment job before describing another mapping as integration-tested.

## Documentation site

The documentation site lives in `docs/` and uses VitePress with pnpm. Use Node.js 20 or later:

```sh
cd docs
pnpm install
pnpm docs:dev      # local preview
pnpm docs:build    # production build into docs/.vitepress/dist
```

The `Documentation site` workflow builds every docs change, and the release workflow publishes the built site to GitHub Pages together with the signed installer release. Write original content and use only openly licensed assets; the site uses the OFL-licensed Noto Sans family.

Commit each changed file in a separate scoped Conventional Commit. Use `scripts/commit-series.ps1` to make a series of one-file commits with explicit messages.
