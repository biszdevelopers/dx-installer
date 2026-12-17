# Release process

## Signing key

Create an Ed25519 release key in a dedicated secret-management environment, not in the repository. For example, OpenSSL can create a PKCS#8 private key:

```sh
umask 077
openssl genpkey -algorithm Ed25519 -out dx-release-ed25519.pem
```

The release command accepts PKCS#8 PEM, base64 Ed25519 key bytes, a raw 32-byte seed, or a raw 64-byte private key. On Unix, it refuses a key file accessible to group or other users. Back up and rotate signing keys through an operator-controlled process; changing keys requires a client release that pins the new public key.

## Local build

Run the platform CI workflow successfully first. Create an immutable tag such as `v1.2.3`, then build with a real HTTPS origin and a private key supplied outside the repository:

```powershell
go test ./...
go vet ./...
go run ./cmd/catalog-check
go run ./cmd/release `
  --version v1.2.3 `
  --origin https://biszdevelopers.github.io/dx-installer `
  --output-dir .\dist `
  --signing-key C:\secure\dx-release-ed25519.pem
```

`--origin` is required and `--fallback-origin` is repeatable. Each origin must be HTTPS with no credentials, port, query, or fragment; an optional path prefix is allowed for project sites such as GitHub Pages. The launchers try the origins in the order given and stop at the first successful download. Every origin serves the same signed binaries, so the embedded SHA-256 digest still verifies whichever origin answered.

The default release artifact matrix builds Windows, macOS, and Linux on amd64 and arm64 plus FreeBSD amd64. The native CI and release verification jobs run on the six Windows/macOS/Linux architecture pairs; FreeBSD amd64 is cross-built and separately exercised in the FreeBSD package-manager integration VM. Explicit target selection is available with `--targets windows/amd64,macos/arm64,linux/amd64`; only publish targets with matching successful verification. The generator validates executable file formats and architectures, signs the release checksum list, and refuses to overwrite an existing version.

The output is `dist/releases/vX.Y.Z`. `SHA256SUMS.sig` is a base64 Ed25519 signature over the exact `SHA256SUMS` bytes; `SHA256SUMS.pub` contains the corresponding base64 public key. The client binary has that key pinned at link time. Run the generated binary's `verify-release --directory` command before deployment.

## Protected GitHub release workflow

The manual workflow accepts a version and requires dispatch from the matching Git tag. The `build` job signs the release once and uploads it; the `pages` job then deploys it to GitHub Pages at `https://biszdevelopers.github.io/dx-installer`.

GitHub Pages needs no repository secret. If `DX_SIGNING_PRIVATE_KEY` is configured, releases are signed with that persistent Ed25519 key; otherwise the build job generates an ephemeral key on the runner. The trade-off is that an ephemeral key gives each release its own signing identity instead of a stable one. Enable Pages once under **Settings → Pages → Build and deployment → Source: GitHub Actions**; the workflow also requests enablement through `actions/configure-pages`. The `github-pages` environment must allow the release tag refs (a `v*` tag policy alongside the `main` branch policy), because releases are dispatched from tags. The `pages: write` and `id-token: write` permissions are declared in the workflow, so no paid plan or external host is required. See [GitHub Pages deployment](github-pages-deployment.md).

The VPS deployment scripts remain in `deployment/` for a future channel but are not part of the release workflow.

The workflow tests all six native Windows/macOS/Linux architecture jobs and gates publication on the disposable package-manager integration workflow. That workflow installs and verifies Ninja through six Linux managers and FreeBSD `pkg` in a FreeBSD 15.1 VM, SQLite through Chocolatey, 7-Zip through WinGet and Scoop on Windows amd64, and actionlint through Homebrew on macOS arm64. The Intel macOS runner is excluded from the live Homebrew test because its outdated formulae have no Intel bottles and build from source for over an hour; Intel macOS remains in the full CI verify matrix. Native jobs build and run the bootstrap catalog command as a smoke check. The release job generates scripts and artifacts on a fresh runner and never prints the private key.

## Rollback

For GitHub Pages, deploy an earlier signed release again: re-run its `Release` workflow run while the `dx-release` artifact is retained, or rebuild it from the matching tag. Each Pages deployment replaces the versioned directory, so there is no server-side history.

The retained VPS channel still has `deployment/scripts/rollback-release.sh`, which validates a prior release and atomically points `current` at it. Do not overwrite a versioned release to repair it; create a new version and retain the defective directory for investigation.
