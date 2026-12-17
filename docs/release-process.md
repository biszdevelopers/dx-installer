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
  --origin https://your-real-hostname `
  --fallback-origin https://your-org.github.io/your-repo `
  --output-dir .\dist `
  --signing-key C:\secure\dx-release-ed25519.pem
```

`--origin` is required and `--fallback-origin` is repeatable. Each origin must be HTTPS with no credentials, port, query, or fragment; an optional path prefix is allowed for project sites such as GitHub Pages. The launchers try the origins in the order given and stop at the first successful download. Every origin serves the same signed binaries, so the embedded SHA-256 digest still verifies whichever origin answered.

The default release artifact matrix builds Windows, macOS, and Linux on amd64 and arm64 plus FreeBSD amd64. The native CI and release verification jobs run on the six Windows/macOS/Linux architecture pairs; FreeBSD amd64 is cross-built and separately exercised in the FreeBSD package-manager integration VM. Explicit target selection is available with `--targets windows/amd64,macos/arm64,linux/amd64`; only publish targets with matching successful verification. The generator validates executable file formats and architectures, signs the release checksum list, and refuses to overwrite an existing version.

The output is `dist/releases/vX.Y.Z`. `SHA256SUMS.sig` is a base64 Ed25519 signature over the exact `SHA256SUMS` bytes; `SHA256SUMS.pub` contains the corresponding base64 public key. The client binary has that key pinned at link time. Run the generated binary's `verify-release --directory` command before deployment.

## Protected GitHub release workflow

The manual workflow accepts a version and requires dispatch from the matching Git tag. One `build` job signs the release once, then two independent jobs deploy the same artifact: `publish` sends it to the VPS origin `https://dx.bisz.dev` and `pages` sends it to GitHub Pages at `https://biszdevelopers.github.io/dx-installer`. A failure in one deployment does not block the other.

Configure the `production` environment with required reviewers and only permit protected release tags. Configure these values:

- Variable `DX_DEPLOY_ROOT`: optional remote static root (defaults to `/srv/www/developers-club-dx`).
- Secret `DX_DEPLOY_HOST`: an SSH `user@host` name.
- Secret `DX_SIGNING_PRIVATE_KEY`: optional maintainer Ed25519 key file contents. When set, releases are signed with the persistent key. When absent, the build job generates an ephemeral Ed25519 key on the runner, so the GitHub Pages channel needs no repository secret; the trade-off is that each such release has its own signing identity instead of a stable one.
- Secret `DX_SSH_PRIVATE_KEY`: deployment SSH private key.
- Secret `DX_SSH_KNOWN_HOSTS`: preverified known-host entries; do not populate this with an unauthenticated `ssh-keyscan` at deployment time.

GitHub Pages needs no secret of its own. Enable it once under **Settings → Pages → Build and deployment → Source: GitHub Actions**; the workflow also requests enablement through `actions/configure-pages`. The `github-pages` environment must allow the release tag refs (a `v*` tag policy alongside the `main` branch policy), because releases are dispatched from tags. The `pages: write` and `id-token: write` permissions are declared in the workflow, so no paid plan or external host is required. See [GitHub Pages deployment](github-pages-deployment.md).

The workflow tests all six native Windows/macOS/Linux architecture jobs and gates publication on the disposable package-manager integration workflow. That workflow installs and verifies Ninja through six Linux managers and FreeBSD `pkg` in a FreeBSD 15.1 VM, SQLite through Chocolatey, 7-Zip through WinGet and Scoop on Windows amd64, and actionlint through Homebrew on macOS arm64. The Intel macOS runner is excluded from the live Homebrew test because its outdated formulae have no Intel bottles and build from source for over an hour; Intel macOS remains in the full CI verify matrix. Native jobs build and run the bootstrap catalog command as a smoke check. The release job generates scripts and artifacts on a fresh runner and never prints the private key. The VPS deployment skips with a notice when its SSH secrets are not configured, and GitHub Pages still deploys. DNS and the VPS, server account, key material, production environment approval, and protected tag must be ready before a VPS release; the GitHub Pages channel needs no secret at all.

## Rollback

Use `deployment/scripts/rollback-release.sh` to validate a retained prior release and atomically point `current` to it. Do not overwrite a versioned release to repair it; create a new version and retain the defective directory for investigation.
