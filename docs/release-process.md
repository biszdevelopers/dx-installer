# Release process

A DX release is an immutable, signed directory published over HTTPS. The same directory is served by every configured origin and contains the bootstrap executables, the launchers, and the Ed25519-signed checksum metadata.

This page covers the mechanics: key handling, the local generator, the artifact matrix, the GitHub Actions workflow, and what rollback actually means.

## Prerequisites

- Go 1.26 or later (the version in `go.mod`).
- A clean, tested checkout.
- An HTTPS origin for the release. The active channel is the GitHub Pages project site, `https://biszdevelopers.github.io/dx-installer`.
- An Ed25519 signing key, or the decision to let CI generate an ephemeral one.
- An immutable tag matching the version, for the workflow path.

Run the same checks locally that CI runs:

```powershell
go test ./...
go vet ./...
go run ./cmd/catalog-check
```

The `CI` workflow additionally checks `gofmt`, parses the generated PowerShell template on Windows, and builds and runs the native bootstrap catalog command on each platform. The `Package manager integration` workflow performs the disposable installs described below.

## Signing keys

### Generating a key

Create the key outside the repository, in a directory only you can read:

```sh
umask 077
openssl genpkey -algorithm Ed25519 -out dx-release-ed25519.pem
```

The repository contains no production signing key. Back up the key through an operator-controlled process. If you lose it, you cannot sign updates that existing clients accept.

### Accepted key formats

`--signing-key` accepts a file containing any of:

| Format | How it is read |
| --- | --- |
| PKCS#8 PEM | `pem.Decode`, then `x509.ParsePKCS8PrivateKey`; the result must be Ed25519 |
| Raw 32-byte seed | Used directly with `ed25519.NewKeyFromSeed` |
| Raw 64-byte private key | Used directly |
| Base64 of a seed or private key | Standard or raw base64, after trimming surrounding whitespace |

The file is read exactly as bytes, so whitespace inside a raw seed is preserved. A text file that happens to contain 32 or 64 bytes is treated as a raw key, not as text. On Unix, a key file with any group or other permission bits is refused:

```text
signing key permissions 644 are too broad; restrict the key to its owner
```

There is no such check on Windows. OpenSSH key format is not accepted.

### Key rotation

The public key is pinned into every released binary at build time. A new signing key therefore requires a client release that pins the new public key. There is no revocation list or remote key update. Keep the old release directories available for clients that still pin the old key.

## Building a release locally

The generator cross-builds every target, so one machine can produce the complete release:

```powershell
go run ./cmd/release `
  --version v1.2.3 `
  --origin https://biszdevelopers.github.io/dx-installer `
  --output-dir .\dist `
  --signing-key C:\secure\dx-release-ed25519.pem
```

The same command in POSIX shells:

```sh
go run ./cmd/release \
  --version v1.2.3 \
  --origin https://biszdevelopers.github.io/dx-installer \
  --output-dir ./dist \
  --signing-key ~/.config/dx/dx-release-ed25519.pem
```

### Flags

| Flag | Required | Default | Meaning |
| --- | --- | --- | --- |
| `--version` | yes | | Immutable version such as `v1.2.3` |
| `--origin` | yes | | Primary HTTPS distribution origin |
| `--fallback-origin` | no | | Additional HTTPS origin; repeatable |
| `--output-dir` | yes | | Local distribution root |
| `--signing-key` | yes | | Ed25519 private key file |
| `--source-dir` | no | `.` | Repository root containing `cmd/bootstrap` |
| `--go` | no | `go` | Go compiler executable |
| `--targets` | no | tested matrix | Comma-separated `platform/architecture` list |

The output is written under `<output-dir>/releases/<version>`. The command prints the version, directory, target list, and the number of signed files.

### Version syntax

The version must match:

```text
vMAJOR.MINOR.PATCH
vMAJOR.MINOR.PATCH-PRERELEASE
```

with no leading zeros and dot-separated prerelease identifiers. Build metadata (`+build`) is not accepted. Examples: `v1.2.3`, `v0.1.0-alpha.1`, `v2.0.0-rc.1`.

### Origin rules

`--origin` and every `--fallback-origin` must be:

- HTTPS;
- a plain hostname (no port, no credentials, no query, no fragment);
- optionally followed by a path prefix that starts with `/`, does not end with `/`, contains no empty segment, and whose segments match `[A-Za-z0-9._~-]+` and are not `.` or `..`.

Valid: `https://biszdevelopers.github.io/dx-installer`.
Invalid: `http://...`, `https://host:8443`, `https://user@host`, `https://host/?x=1`, `https://host/dx/`, `https://host//dx`, `https://host/../dx`.

Fallback origins are embedded after the primary origin, in the order given, and must be distinct from each other and from the primary. Every origin must serve the same signed bytes; the launcher verifies the embedded bootstrap digest whichever origin answers.

### What the generator validates

Before writing anything:

- the version, origins, output directory, target list, and Ed25519 key lengths;
- that the private key's public half equals the supplied public key;
- that no target repeats.

For each cross-built binary it:

- builds `./cmd/bootstrap` with `CGO_ENABLED=0`, `GOENV=off`, `GOFLAGS=`, `GOTOOLCHAIN=local`, `GOWORK=off`;
- uses `-trimpath -buildvcs=false` and linker flags `-s -w -buildid= -X developers-club-dx/internal/security.PinnedEd25519PublicKey=<key>`;
- checks the file is regular, executable (on non-Windows hosts for non-Windows targets), and has the correct format and architecture:
  - Windows: PE, amd64 or arm64;
  - macOS: Mach-O, amd64 or arm64;
  - Linux/FreeBSD: ELF, amd64 or arm64, with FreeBSD OS ABI required for FreeBSD and rejected for Linux.

Then it:

- refuses to continue if `releases/<version>` already exists;
- stages everything in a temporary directory under `releases/`;
- renders `install.ps1` if a Windows target exists, and `install.sh` if any other target exists;
- writes `RELEASE` and `SHA256SUMS.pub`;
- hashes every other staged file;
- writes `SHA256SUMS`, signs its exact bytes, and writes `SHA256SUMS.sig`;
- re-verifies the signature and the staged directory with the same strict checks the client uses;
- atomically renames the staging directory to `releases/<version>`.

An existing version directory is never overwritten. To repair a release, publish a new version.

## Artifact matrix

`DefaultTargets()` is:

| Target | Bootstrap file | Native CI runner |
| --- | --- | --- |
| `windows/amd64` | `dx-bootstrap-windows-amd64.exe` | `windows-2025` |
| `windows/arm64` | `dx-bootstrap-windows-arm64.exe` | `windows-11-arm` |
| `macos/amd64` | `dx-bootstrap-macos-amd64` | `macos-15-intel` |
| `macos/arm64` | `dx-bootstrap-macos-arm64` | `macos-15` |
| `linux/amd64` | `dx-bootstrap-linux-amd64` | `ubuntu-24.04` |
| `linux/arm64` | `dx-bootstrap-linux-arm64` | `ubuntu-24.04-arm` |
| `freebsd/amd64` | `dx-bootstrap-freebsd-amd64` | Cross-built; exercised in a FreeBSD 15.1 VM |

The six native pairs run the full verify matrix in both `CI` and `Release`. FreeBSD amd64 is cross-built and is exercised only through the package-manager integration workflow. Explicit selection uses, for example:

```powershell
go run ./cmd/release ... --targets windows/amd64,macos/arm64,linux/amd64
```

Only publish targets whose platform verification succeeded. A release can technically be generated for a subset; the launchers then simply omit the missing targets and reject them at runtime.

## Release directory contents

After generation, `releases/vX.Y.Z` contains only regular files:

| File | Contents |
| --- | --- |
| `dx-bootstrap-<platform>-<arch>[.exe]` | One executable per target |
| `install.sh` | POSIX launcher, if any non-Windows target |
| `install.ps1` | PowerShell launcher, if any Windows target |
| `RELEASE` | `version=`, `origin=`, `fallback-origin=` lines, sorted `target=` lines |
| `SHA256SUMS` | Sorted `<hex>  <name>` lines for every file except `SHA256SUMS.pub` |
| `SHA256SUMS.sig` | Base64 Ed25519 signature over `SHA256SUMS`, with a newline |
| `SHA256SUMS.pub` | Base64 Ed25519 public key, with a newline |

`SHA256SUMS` covers `RELEASE`, every generated launcher, and every bootstrap binary. It does not cover itself, its signature, or the public key.

## Verify before publishing

Use the generated binary for the current machine:

```powershell
.\dist\releases\v1.2.3\dx-bootstrap-windows-amd64.exe verify-release --directory .\dist\releases\v1.2.3
```

```sh
./dist/releases/v1.2.3/dx-bootstrap-linux-amd64 verify-release --directory ./dist/releases/v1.2.3
```

The command checks the signature against the pinned key, checks that `SHA256SUMS.pub` equals the pinned key, checks the directory inventory, and re-hashes every file. It fails on the first problem.

## The `Release` workflow

`.github/workflows/release.yml` is manual (`workflow_dispatch`) and takes one input: `version`. It cannot be dispatched for a version that does not match the checked-out ref:

```text
[[ "$GITHUB_REF" == "refs/tags/$RELEASE_VERSION" ]]
```

Dispatch it from the tag. The version must also match the version regex, and `DX_PAGES_ORIGIN` must be HTTPS.

Workflow-level permissions are `contents: read`. Concurrency is grouped as `dx-production-release` with `cancel-in-progress: false`.

### Jobs

| Job | Runner | Timeout | What it does |
| --- | --- | --- | --- |
| `verify` | 6 native runners | 25 min | `go test`, `go vet`, `catalog-check`, Windows template parse, native bootstrap build and catalog smoke check |
| `package-manager-integration` | Reusable workflow | Per-job, up to 45 min | Live installs through package managers |
| `build` | `ubuntu-24.04` | 45 min | Prepares the key, runs the release generator, uploads `dx-release` |
| `pages` | `ubuntu-24.04` | 20 min | Builds docs, assembles the site, deploys, verifies |

`build` needs both `verify` and `package-manager-integration`. `pages` needs `build`. A failed platform job or integration job blocks publication.

### The `build` job in detail

1. Checks out the tag and sets up Go from `go.mod`.
2. Validates the version regex, the tag/version match, and the HTTPS origin.
3. Repeats `go test ./...`, `go vet ./...`, and `go run ./cmd/catalog-check`.
4. Writes the signing key to `$RUNNER_TEMP/dx-signing-key`:
   - if `secrets.DX_SIGNING_PRIVATE_KEY` is set, its contents are written as-is;
   - otherwise `openssl genpkey -algorithm Ed25519` creates an ephemeral key and the job emits a warning annotation.
   It then sets mode `600`.
5. Runs `go run ./cmd/release` with the Pages origin and the temporary key path.
6. Removes the key file with `if: always()`.
7. Uploads `$RUNNER_TEMP/dx-distribution` as the `dx-release` artifact with 7-day retention.

The key is never printed by the workflow. An ephemeral key is internally consistent because the binary pins its matching public key, but it gives every release a separate identity and no continuity across versions.

### The `pages` job in detail

The job declares `environment: github-pages` and adds `pages: write` and `id-token: write` to the job permissions. It builds the documentation site, downloads the release artifact, assembles the site, deploys it, and runs the post-deploy check. The exact layout and failure modes are on the [GitHub Pages deployment](github-pages-deployment.md) page.

## Required secrets and settings

| Name | Required | Purpose |
| --- | --- | --- |
| `DX_SIGNING_PRIVATE_KEY` | No | Persistent Ed25519 signing key. If absent, an ephemeral key is generated. |
| `GITHUB_TOKEN` | Automatic | Used by `actions/configure-pages` for enablement; also standard workflow access. |

No secret is required for GitHub Pages itself. There is no deploy key, no PAT, and no external hosting account. The `github-pages` environment must allow the tag ref: a `v*` tag policy alongside any branch policy, because releases are dispatched from tags. Pages must be enabled with the GitHub Actions source; the workflow requests enablement but the repository setting is the durable configuration.

## Package-manager integration coverage

The reusable workflow provisions disposable environments and runs real installs:

| Tool | Manager | Environment |
| --- | --- | --- |
| SQLite | Chocolatey | Windows amd64 |
| 7-Zip | WinGet, Scoop | Windows amd64 |
| actionlint | Homebrew | macOS arm64 |
| Ninja | APT, DNF, YUM, Pacman, Zypper, APK | Debian trixie-slim, Fedora, Rocky 8, Arch, openSUSE Tumbleweed, Alpine containers |
| Ninja | FreeBSD `pkg` | FreeBSD 15.1 VM |

Intel macOS is excluded from the live Homebrew test because its outdated formulae have no Intel bottles and compile from source for over an hour; it remains in the full verify matrix. This coverage is a subset of the catalog. Other manager/tool combinations are not claimed as live-tested.

## Rollback

### GitHub Pages

Pages has no server-side history. Every deployment replaces the whole site.

1. Re-run the earlier `Release` workflow run while its `dx-release` artifact is retained (7 days), or rebuild the release from the matching tag.
2. Approve the deployment for the `github-pages` environment.

Re-running an old release also redeploys the documentation built from that tag, so newer docs are replaced too. If the old artifact has expired, rebuilding from the tag produces the same signed directory only if the same signing key and origin are used; an ephemeral key produces a different signature and a different pinned key in the binaries.

### Optional VPS channel

The `deployment/` scripts are retained for a future channel and are not part of the release workflow:

- `publish-release.sh` validates a local release, uploads it to a staging directory, checks the configured public key, the version and origin metadata, the signature, and every checksum remotely, then moves the directory into place and atomically switches the `current` symlink and stable `install.sh` / `install.ps1` links.
- `rollback-release.sh` re-verifies a previously published version and switches `current` back to it. Older releases are retained.
- `check-published-release.sh` checks HTTPS endpoints, cache headers, and that the host has no dynamic `/api/health` route.

These scripts require SSH access, `openssl`, `sha256sum`, `rsync`, and GNU `mv -T` on the server. They are also the only channel with a true versioned history and an atomic rollback.

## Failure checklist

- The version already exists: choose a new version; do not delete or overwrite the old directory.
- The key is rejected: confirm it is Ed25519, in an accepted format, and owner-only on Unix.
- The origin is rejected: remove the port, credentials, query, fragment, trailing slash, or `..` segment.
- The workflow refuses to run: dispatch it from the exact tag, and confirm the tag matches the input.

## Related pages

- [Security model](security.md) and [GitHub Pages deployment](github-pages-deployment.md).
- [Offline installation](offline-installation.md) and [Troubleshooting](troubleshooting.md).
