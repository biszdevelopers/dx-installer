# Security model

DX installs software, changes `PATH`, and runs vendor and package-manager commands, so it treats an installation as a consequential operation. This page describes the actual trust boundaries in the code: what is signed, what is verified, what is merely bounded, and what DX cannot defend against.

The short version:

- The bootstrap launcher trusts HTTPS and a SHA-256 digest embedded in the launcher itself.
- The release directory is signed with Ed25519, and the client pins a public key at build time.
- Tool archives are pinned by SHA-256 in the catalog compiled into the client.
- Package-manager installs inherit the trust of the manager and its configured repositories.
- DX is not a sandbox, a package proxy, or a certificate authority.

## Trust boundaries at a glance

| Component | Trusted because | Verified by |
| --- | --- | --- |
| `install.sh` / `install.ps1` | Served over HTTPS from the configured origin | Nothing inside DX; inspect it before running |
| Bootstrap executable | Downloaded by the launcher | SHA-256 embedded in the launcher for that target |
| Release metadata | Signed by the release key | Ed25519 signature over `SHA256SUMS`, checked by `verify-release` |
| Tool archive | Catalog pin compiled into the client | SHA-256 before extraction |
| Offline bundle | Signed with the client's pinned key | Ed25519 over `bundle.json` plus catalog pins |
| Package-manager payload | The package manager and its repositories | The package manager, not DX |
| Vendor setup script | Shipped inside the installed tool archive | Archive digest, then a typed action allowlist |

## The bootstrap launcher

The release generator writes one launcher per platform family: `install.sh` when the target set contains any non-Windows target, and `install.ps1` when it contains a Windows target. Each launcher embeds:

- the release version;
- the ordered origin list, including fallback origins;
- a per-target map of bootstrap executable name and SHA-256 digest.

The launcher does not read `SHA256SUMS`, `SHA256SUMS.sig`, or `SHA256SUMS.pub`. Its integrity decision is: download `releases/<version>/<bootstrap name>` from an origin, hash it, compare with the embedded digest, and only then execute it. That digest is the real gate for a normal `curl | sh` or `irm | iex` installation.

### POSIX launcher (`install.sh`)

- Detects the architecture from `uname -m` (`x86_64`/`amd64`, `aarch64`/`arm64`, `i386`-`i686`, `armv7l`/`armv6l`, `riscv64`) and the platform from `uname -s` (`Darwin`, `Linux`, `FreeBSD`).
- Rejects any platform/architecture pair that has no entry in the generated target map.
- Tries origins in the order they were embedded and stops at the first successful download.
- Uses `curl` with `--proto '=https'` and `--proto-redir '=https'`, so both the initial request and every redirect must be HTTPS. It also sets `--tlsv1.2` (TLS 1.2 or newer), a 20 second connect timeout, a 600 second total timeout, and a 134217728 byte (128 MiB) maximum file size.
- Hashes with `sha256sum`, `shasum -a 256`, or `sha256 -q`, whichever exists. If none exists, it refuses to execute the downloaded file.
- Sets mode `700` on the binary, forwards all arguments, preserves the exit status, and removes its `mktemp -d` directory on exit, `HUP`, `INT`, and `TERM`.
- Reattaches stdin to `/dev/tty` when the script was piped and a controlling terminal exists.

### PowerShell launcher (`install.ps1`)

- Reads `PROCESSOR_ARCHITEW6432` first, then `PROCESSOR_ARCHITECTURE`, and accepts `AMD64`/`X64`, `ARM64`, `X86`/`I386`.
- Sets the process TLS protocol to TLS 1.2 and calls `Invoke-WebRequest` with `-UseBasicParsing`, a 600 second timeout, and `-MaximumRedirection 0`. The PowerShell launcher therefore rejects redirects entirely rather than following them.
- Rejects a downloaded file larger than 128 MiB, hashes it with `System.Security.Cryptography.SHA256`, and compares against the embedded digest before invoking it.
- Returns an exit code instead of exiting when evaluated in-process (`irm | iex`), and removes its unique temporary directory in `finally`.

The launcher itself has no signature to check. Whoever controls the origin, or the TLS path to it, can serve a different launcher. Downloading and reading the launcher before running it is the only mitigation; a one-line pipeline hides that step but does not remove the boundary.

## The signed release

`cmd/release` builds the bootstrap binaries, renders the launchers, writes metadata, hashes the directory, and signs the checksum list.

### What the Ed25519 signature covers

`SHA256SUMS.sig` is the base64 encoding of a 64-byte Ed25519 signature over the exact bytes of `SHA256SUMS`. `SHA256SUMS` contains one line per release file, in the form `<64 lowercase hex>  <filename>`, sorted by filename. It covers every file in the release directory except `SHA256SUMS.pub` itself: the bootstrap executables, every generated launcher, and `RELEASE`.

It does not cover:

- `SHA256SUMS` itself (it is the signed message);
- `SHA256SUMS.sig` (the signature);
- `SHA256SUMS.pub` (the public key; it is compared with the pinned key instead).

### What the client pins

The bootstrap binary is built with:

```text
-X developers-club-dx/internal/security.PinnedEd25519PublicKey=<base64 public key>
```

The public key is derived from the signing key at build time, so each released binary pins the key that signed its own release. `dx-bootstrap verify-release --directory PATH` then:

1. reads `SHA256SUMS` and `SHA256SUMS.sig`;
2. decodes the signature and verifies it against the pinned key;
3. reads `SHA256SUMS.pub`, decodes it, and requires it to equal the pinned key;
4. requires `RELEASE` to be covered by the checksum list;
5. requires `SHA256SUMS`, `SHA256SUMS.sig`, and `SHA256SUMS.pub` to exist;
6. rejects any non-regular file and any payload file not listed in `SHA256SUMS`;
7. re-hashes every listed file and compares it with its digest.

A release with an unsigned extra file, a missing metadata file, a duplicate or reserved filename, or a mismatched digest fails this check. The release generator runs the same verification against its staging directory before publishing.

The chain for a hosted install is: HTTPS origin → launcher → embedded bootstrap hash → bootstrap's pinned release key. The launcher never checks the signature, so an attacker who can serve a launcher can also serve a matching binary. The signature matters when the release directory is obtained separately, inspected, mirrored, or archived.

## Multi-origin downloads

`--origin` is required and `--fallback-origin` is repeatable. Origins are embedded in the launchers in the given order, and the first successful download wins. Every origin is expected to serve byte-identical signed release files, so the embedded SHA-256 digest still verifies regardless of which origin answered. A fallback origin is not independently signed; it is trusted exactly as much as the primary origin, which is why the digest check remains mandatory.

Origin syntax is validated strictly: HTTPS, a plain hostname, no credentials, no port, no query, no fragment, no opaque component. An optional path prefix is allowed for project sites such as `/dx-installer`; it must start with `/`, must not end with `/`, must not contain `//`, and each segment must match `[A-Za-z0-9._~-]+` and must not be `.` or `..`. Duplicate origins are rejected.

## Direct tool downloads

Direct artifact downloads go through `internal/sources`. Each source must have:

- an HTTPS URL with a host, no credentials, and no fragment;
- a 64-character hexadecimal SHA-256 digest;
- a non-negative size;
- either both an Ed25519 public key and signature, or neither;
- a kind of `official`, `regional`, or `custom`;
- optional redirect hosts that contain no `/`, `:`, `@`, `?`, or `#`.

The downloader enforces:

| Control | Value |
| --- | --- |
| Redirects | At most 5; every redirect must be HTTPS, without credentials, to the same authority or an allowlisted host |
| Attempts per source | 3 by default, capped at 5 |
| Timeout | 10 minutes per attempt by default |
| Backoff | 250 ms exponential with jitter, capped at 30 seconds; `Retry-After` is honored |
| Download size | 1 GiB by default; a catalog artifact limit can raise it to at most 8 GiB |
| Compression | `Accept-Encoding: identity` |
| Integrity | Exact byte count when declared, then SHA-256, then an optional Ed25519 signature |

Retries happen only for transient failures: network errors, HTTP 408, 429, 5xx, and truncated bodies. Integrity failures, cancellation, and timeouts are not retried, and an integrity failure never falls back to another source. When a source supplies an Ed25519 key and signature, the signature is verified over the SHA-256 digest bytes, not over the payload itself. A regional mirror is eligible only when its declared SHA-256 (and size, when the official source declares one) matches the official artifact, so a mirror cannot substitute different bytes.

For catalog artifacts, DX supplies only the SHA-256 pin. The catalog does not provide a publisher public key for these archives, so the optional Ed25519 field is unused for them. The supported Go, Android command-line tools, and Zephyr SDK archives publish checksums but no detached publisher signatures. DX verifies the catalog digest; it cannot verify a publisher signature that was never published.

## Archive extraction defenses

Archives are extracted by `internal/artifacts` into an empty staging directory. Before writing anything, it requires a context, a regular archive file, a real (non-symlink) destination directory, and an empty destination. The declared archive root must be `.` or a clean relative path that is not absolute, not `..`, contains no backslash, colon, or NUL, and does not start with `../`.

For every member:

- Names must be non-empty, contain no NUL and no backslash, and must not be absolute. Repeated `./` prefixes are stripped. The cleaned path must equal the original path and must not be `..` or start with `../`.
- Members must stay inside the declared root. Unsafe segments (empty, `.`, `..`, colon, NUL) are rejected. On Windows, reserved device names such as `CON` and `NUL` are rejected.
- Duplicate paths are rejected.
- tar accepts only directories, regular files, and symbolic links. Hard links, devices, and FIFOs are rejected. ZIP rejects symbolic links entirely. 7z accepts regular files and directories, and reads link targets only with a 4096-byte cap and no NUL.
- Symbolic link targets must be relative, non-empty, free of backslash, colon, and NUL, must resolve inside the root, and must not use a Windows device name. Writing through a previously created symbolic link ancestor is rejected, so a later entry cannot escape through an earlier link.
- Entry count is limited to 100,000 and expanded bytes to 2 GiB by default; a catalog artifact can set its own expanded limit. tar.xz decompression also caps the dictionary at 64 MiB. Extracted modes are normalized to `0644` or `0755`.
- The archive must actually contain the declared root.

These checks stop path traversal, absolute paths, link escapes, write-through-link attacks, duplicate entries, unsupported special files, and unbounded expansion. They do not make a malicious archive safe if its contents match the catalog digest; they only constrain where it can write.

## Publication and immutability

An installation target must not already exist. DX never replaces an existing installation, and it treats an uncertain or broken existing installation as a blocker to be preserved.

The staging directory is published with a platform-specific non-replacing operation:

| Platform | Operation |
| --- | --- |
| Linux | `renameat2` with `RENAME_NOREPLACE` |
| macOS | `renamex_np` with `RENAME_EXCL` |
| Windows | `MoveFile`, which fails when the destination exists |
| FreeBSD and other BSDs | Create the target as a reservation, copy contents while refusing symlinks and special files, then remove staging |

The parent directory is created with mode `0700` and must be a real directory. The one typed post-install action, Zephyr SDK setup, runs the bundled setup script with a 2 hour timeout and 16 KiB of captured output; if it fails, the target is removed. Only `ZephyrSDKSetup` is accepted as an action value.

## Offline bundles

A signed bundle is a directory containing `bundle.json`, `bundle.sig`, and the listed payloads. Verification requires an absolute directory path, a real directory root, the pinned client key, and the embedded catalog. It then enforces:

- `bundle.json` is a regular file of at most 4 MiB; `bundle.sig` is a regular file of at most 4096 bytes and decodes to a 64-byte signature.
- The Ed25519 signature over the exact `bundle.json` bytes is valid for the pinned key.
- JSON decoding rejects unknown fields and trailing data. `schema_version` must be `1`.
- The bundle platform and architecture must equal the current machine.
- Every payload filename must be a safe base name, every SHA-256 must be well formed, and each tool payload must declare a version and must not be executable.
- Each tool must exist in the catalog, and its version, SHA-256, and download limit must match the catalog entry for this platform and architecture.
- Each payload file must be a regular non-symlink file, unchanged between `lstat` and open, within its size limit, and match its signed SHA-256.
- Payloads are limited to 8 GiB each (1 GiB for the optional bootstrap), with a 32 GiB aggregate.
- No tool and no filename may repeat, and at least one tool artifact is required.
- The directory must contain exactly the expected files; extra files, missing files, and non-regular members are rejected.

The bundle's tool IDs, versions, hashes, and size limits are therefore checked twice: once against the signature and once against the compiled catalog.

## Local archives

`--offline-archive tool-id=/absolute/path` requires an absolute path to a regular non-symlink file, checks the same file identity before and after opening, enforces the download size limit, and verifies the SHA-256 against the catalog pin. The optional Ed25519 arguments exist in the API, but the install path supplies none, so a local archive is digest-verified only. DX copies the archive into its temporary workspace; the original file stays under the user's control.

## Command execution and approval

- A plan discloses the package identifier or artifact source, scope, install path, digest, size, setup action, and proposed persistent `PATH` changes. Execution requires explicit approval, then an inventory rescan; a changed plan returns for fresh review.
- Manifests cannot contain arbitrary shell commands or executable paths. Vendor setup is a typed action, and the only implemented value is the Zephyr SDK setup.
- Package-manager commands are typed argument arrays. The Windows batch path is used only for `.bat` and `.cmd` executables, rejects shell metacharacters in the executable and arguments, and invokes `cmd.exe` with `/d /s /c`.
- On Unix, a privileged command uses `sudo` or `doas` when available and when not already root. DX does not install a package manager, add a repository, or edit a manager's persistent configuration.
- Package-manager transactions run serially. DX does not accept license or source agreements on the user's behalf.

## Temporary data and privacy

The CLI creates a unique temporary workspace with owner-only permissions where supported and removes it on exit. It creates no permanent DX configuration, service, scheduled task, or telemetry. Registry installer caches are isolated to the temporary workspace and removed with it. Package-manager caches belong to the managers and are neither managed nor deleted.

`inventory --json` can include executable paths, and a saved diagnostic report is redacted but still local. Treat redirected JSON output as diagnostic data. The static host receives no inventory or installation results; there is no DX backend to send them to.

## What DX does not protect against

- **A compromised origin or TLS path.** GitHub Pages, a DNS or CA compromise, or a malicious mirror can replace the launcher. The embedded hash protects the binary only if the launcher is genuine.
- **A compromised release key or maintainer machine.** Anyone holding the signing key can sign a release that the matching client accepts.
- **Key continuity when the CI key is ephemeral.** Each release can have a different signing identity. There is no revocation list or key rotation protocol; changing the pinned key requires a new client release.
- **Publisher compromise.** If a publisher's archive is malicious but matches the catalog pin, DX installs it. DX does not have publisher signatures for the supported archives and does not scan payloads for malware.
- **Catalog mistakes.** The SHA-256 pins are compiled into the client. A wrong or stale pin is not independently re-derived at install time.
- **Package-manager trust.** DX does not verify repository ownership, signing keys, or configured source URLs. It also cannot stop a manager from running its own scripts as root after the user approves.
- **Vendor setup scripts.** The Zephyr SDK setup script runs with the user's privileges (and needs 7-Zip on Windows). It is not sandboxed.
- **A malicious or careless approval.** A user can approve a plan that installs an unwanted or compromised package.
- **Local attackers with the same user account.** Environment variables such as `LOCALAPPDATA`, `TMPDIR`, and `PATH` influence paths and commands. DX validates that paths are absolute and that directories are real, not who owns them.
- **Secrets in the terminal or shell history.** DX does not manage credentials for package managers or registries.
- **Denial of service.** Size, entry, redirect, retry, and timeout limits bound the damage, but they are limits, not guarantees of availability.
- **Caching behavior of GitHub Pages.** DX controls the content it uploads, not the HTTP cache headers GitHub adds. The optional VPS channel uses Caddy with no-store headers, but that channel is not part of the release workflow.

## Verifying a release yourself

```powershell
# From the release directory, with a bootstrap binary built for this machine:
.\dx-bootstrap-windows-amd64.exe verify-release --directory .\releases\v1.2.3
```

```sh
# POSIX equivalent:
./dx-bootstrap-linux-amd64 verify-release --directory ./releases/v1.2.3
```

The command prints the number of verified artifact checksums or fails on the first mismatch. It checks the signature, the pinned key equality, the directory contents, and every digest. It does not check that the version in `RELEASE` is the version you expected, and it does not check the origin metadata; compare those yourself if they matter.

## Related pages

- [Release process](release-process.md) for signing keys, the artifact matrix, and the workflow.
- [GitHub Pages deployment](github-pages-deployment.md) for the hosting channel.
- [Offline installation](offline-installation.md) for bundle creation and use.
- [Source selection](source-selection.md) and [regional support](regional-support.md) for download policy.
- [Architecture](architecture.md) for how the packages fit together.
