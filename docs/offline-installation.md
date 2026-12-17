# Offline installation

DX supports two offline mechanisms for tools that have a direct archive in the embedded catalog: a catalog-pinned local archive, and a signed platform-specific offline bundle. Package-manager installs can also use repositories and caches that the operating system already has configured; DX does not create or manage those shared caches.

Both mechanisms end in the same place: the payload is verified against the embedded catalog, extracted to a temporary staging directory, and published to the planned user-level tool location (for example `%LOCALAPPDATA%\Programs\<tool-id>\<version>` on Windows or `~/.local/opt/<tool-id>/<version>` on macOS, Linux, and BSD; see [source selection](source-selection.md)). Neither mechanism downloads anything.

## Use a local archive

For a tool with a direct archive, give DX the path to the archive with `--offline-archive tool-id=absolute-path`. The flag is repeatable for different tools.

```powershell
go run ./cmd/bootstrap plan --tools go --offline-archive go=C:\artifacts\go1.27.3.windows-amd64.zip
go run ./cmd/bootstrap install --tools go --offline-archive go=C:\artifacts\go1.27.3.windows-amd64.zip --yes
```

### What is checked before planning

- The tool must have an artifact for the current platform and architecture. Otherwise the plan is blocked with `custom and offline sources require a platform-specific artifact pinned in the catalog`.
- The path must be absolute. A relative path is blocked with `offline archive path must be absolute`.
- The path must be an existing regular, non-symlink file. Otherwise the plan is blocked with `offline archive must be an existing regular, non-symlink file`.
- A custom source and an offline archive cannot both be set for the same tool.

### What is checked during installation

DX copies the file into a private temporary workspace instead of extracting the original in place:

- The workspace is created under the temporary root and restricted to mode 0700.
- The copied file is written as `dx-offline-*.partial` with mode 0600.
- After opening, DX confirms the file is still the same regular file it inspected (`offline archive changed while it was being opened` otherwise).
- The copy is hashed and compared to the catalog SHA-256. A mismatch fails with an integrity error and never falls back.
- The copy is limited to the downloader's size limit: the catalog's `max_download_bytes` when set, otherwise 1 GiB, with a hard maximum of 8 GiB.
- No Ed25519 signature is checked for a plain local archive; only the catalog digest and size.
- The workspace, including the copy, is removed after the operation. The original archive is left untouched.

Extraction then enforces the catalog's archive root and format, expanded-size limits, and rejection of unsafe paths and links. If the versioned install target already exists, the plan is blocked with `the versioned user-level installation target already exists and will not be replaced`.

## Create a signed bundle

The maintainer utility `cmd/offline-bundle` packages catalog-pinned archives and signs the bundle metadata with the Ed25519 key trusted by the client. A bundle targets one operating system and architecture.

```powershell
go run ./cmd/offline-bundle `
  --platform windows `
  --arch amd64 `
  --output C:\artifacts\dx-offline-windows-amd64 `
  --signing-key C:\secure\dx-release-ed25519.key `
  --artifact go=C:\artifacts\go1.27.3.windows-amd64.zip
```

Required flags are `--platform`, `--arch`, `--output`, `--signing-key`, and at least one `--artifact`. `--artifact` is repeatable as `tool-id=archive-path`, once per tool; paths are resolved to absolute paths. `--bootstrap` is optional and includes a platform bootstrap executable.

| Flag | Meaning |
| --- | --- |
| `--platform` | `windows`, `macos`, `linux`, or `bsd` |
| `--arch` | `amd64`, `arm64`, `386`, `arm`, or `riscv64` |
| `--output` | New output directory for the signed bundle; it must not already exist |
| `--signing-key` | Maintainer Ed25519 private key file |
| `--artifact` | `tool-id=archive-path`; the tool must have a catalog artifact for the target platform and architecture |
| `--bootstrap` | Optional platform bootstrap executable to include |

Supported platform and architecture pairs:

| Platform | Architectures |
| --- | --- |
| Windows | amd64, arm64, 386 |
| macOS | amd64, arm64 |
| Linux | amd64, arm64, 386, arm, riscv64 |
| BSD | amd64 |

### What creation does

- Each `--artifact` is looked up in the embedded catalog. An unknown tool or a missing platform archive is an error.
- The payload filename is `<tool-id>-<os>-<arch>-<version>.<format>`, and `max_bytes` is taken from the catalog artifact's `max_download_bytes`.
- Each `--artifact` source path is resolved to an absolute path and must name a regular non-symlink file. It is copied with a size cap and must hash to the catalog SHA-256. A mismatch is `bundle source does not match its catalog SHA-256 digest`.
- With `--bootstrap`, the executable is first checked against the target platform and architecture, then hashed. It is named `dx-bootstrap-<os>-<arch>` with `.exe` on Windows. BSD is verified as FreeBSD.
- The output directory is created with mode 0700 and payloads are written with mode 0600, or 0700 for an executable payload. Metadata and signature are written with mode 0600.
- Artifacts are sorted by tool ID. `bundle.json` is two-space indented JSON with a trailing newline.
- The Ed25519 signature covers the exact bytes of `bundle.json`. It is base64 encoded, followed by a newline, in `bundle.sig`.
- On any failure the partially created bundle directory is removed.

The signing key is a maintainer secret and must match the public key pinned in the client. Never distribute the private key with a bundle.

## Bundle layout and metadata

```text
dx-offline-windows-amd64/
  bundle.json
  bundle.sig
  go-windows-amd64-1.27.3.zip
  dx-bootstrap-windows-amd64.exe
```

`bundle.json` has this shape:

```json
{
  "schema_version": 1,
  "platform": "windows",
  "architecture": "amd64",
  "artifacts": [
    {
      "tool_id": "go",
      "version": "1.27.3",
      "file": "go-windows-amd64-1.27.3.zip",
      "sha256": "<64 hex characters>"
    }
  ],
  "bootstrap": {
    "file": "dx-bootstrap-windows-amd64.exe",
    "sha256": "<64 hex characters>",
    "executable": true
  }
}
```

| Field | Rules |
| --- | --- |
| `schema_version` | Must be exactly `1` |
| `platform`, `architecture` | Must match the machine running the client |
| `artifacts[].tool_id` | Must exist in the embedded catalog |
| `artifacts[].version` | Must equal the catalog artifact version |
| `artifacts[].file` | Safe basename matching `^[A-Za-z0-9][A-Za-z0-9._+-]{0,200}$`, unique |
| `artifacts[].sha256` | Must equal the catalog SHA-256 |
| `artifacts[].max_bytes` | Must equal the catalog download limit; defaults to 1 GiB when absent; at most 8 GiB |
| `artifacts[].executable` | Not allowed for a tool archive |
| `bootstrap` | Optional; `executable` must be true, and `tool_id` and `version` must be absent |

Unknown JSON fields and trailing JSON data are rejected. The signature is verified over the file's exact bytes, so any edit to `bundle.json`, including whitespace, invalidates it.

## How a bundle is verified

`--offline-bundle` is a single directory, resolved to an absolute path. The client verifies the bundle before planning. Verification proceeds in this order:

1. The path must be absolute.
2. The pinned Ed25519 public key must be available. It is compiled into release builds; without it the error is `pinned bundle verification key is unavailable`.
3. The embedded catalog must be available.
4. The root must be a real directory, not a symlink.
5. `bundle.json` is read as a regular file, at most 4 MiB. `bundle.sig` is read as a regular file, at most 4096 bytes.
6. The base64 signature is decoded and verified against the pinned key over the exact `bundle.json` bytes. Failure: `offline bundle metadata signature is invalid`.
7. The JSON is decoded with unknown fields disallowed, then checked for trailing data.
8. The schema version and the platform and architecture are checked.
9. Each payload entry is validated (filename, digest, version, executable flag, size), and its version, SHA-256, and size limit must match the embedded catalog for this platform.
10. Each payload file is verified as a regular non-symlink file within its size limit and hashed. The digest must match the signed metadata.
11. Tool payloads are summed against the aggregate limit, and duplicate tool IDs are rejected.
12. The optional bootstrap payload is checked and hashed with a 1 GiB limit.
13. At least one tool artifact must be present.
14. The directory must contain exactly `bundle.json`, `bundle.sig`, and the listed payloads. Extra files are rejected as unsigned, and every member must be a regular file.

### Size limits

| Item | Limit |
| --- | --- |
| `bundle.json` | 4 MiB |
| `bundle.sig` | 4096 bytes |
| Each tool payload | Catalog download limit, or 1 GiB when unset; hard maximum 8 GiB |
| Bootstrap executable payload | 1 GiB |
| Aggregate tool payloads | 32 GiB |

### Rejection rules

A bundle is rejected when, among other checks:

- The root is not an absolute real directory.
- The signature is invalid, the key is unavailable, or the catalog is unavailable.
- The JSON has unknown fields, trailing data, or a schema version other than 1.
- The platform or architecture differs from this machine: `offline bundle targets <os>/<arch>, but this machine is <os>/<arch>`.
- A payload filename is unsafe, repeated, or not a plain basename.
- A SHA-256 is missing or malformed.
- A tool payload omits a version, or is marked executable.
- A payload's maximum size is negative, above 8 GiB, or above 1 GiB while executable.
- A tool is unknown, repeated, or not pinned by the catalog for this platform with the same version, digest, and size limit.
- A payload's digest does not match the signed metadata, or its file is a symlink or not regular.
- The aggregate size exceeds 32 GiB.
- A bootstrap payload names a tool or version, is not executable, or repeats a filename.
- No tool artifacts are listed.
- The directory has missing, unsigned, or non-regular members.

Bundles are bound to one platform and architecture, so a Windows amd64 bundle cannot be used on Linux or arm64.

## Use a bundle

From the Sources screen, press `b` to load a bundle. From the CLI, pass it to `plan` or `install`:

```powershell
go run ./cmd/bootstrap plan --tools go --offline-bundle C:\artifacts\dx-offline-windows-amd64
go run ./cmd/bootstrap install --tools go --offline-bundle C:\artifacts\dx-offline-windows-amd64 --yes
```

The bundle directory stays where the operator placed it. DX verifies it before planning, then uses the selected payload as a local archive for the matching tool. Combining flags for different tools is allowed:

```powershell
go run ./cmd/bootstrap plan `
  --tools go,zephyr-sdk `
  --offline-bundle C:\artifacts\dx-offline-windows-amd64 `
  --offline-archive zephyr-sdk=C:\artifacts\zephyr-sdk-windows-amd64.zip
```

An explicitly supplied custom URL and a bundle payload cannot both supply the same tool: `tool "go" has both a custom source and an offline bundle archive` (using the tool's ID). Two different offline archives for the same tool are rejected with `tool "go" has multiple offline archives configured`.

## Limits

- Only tools with a direct archive and a catalog digest can be supplied as local archives or bundle payloads.
- A package-manager-only tool still needs its configured package manager and a reachable or pre-populated repository.
- A registry-backed tool needs its runtime and registry access; offline bundles do not carry registry caches.
- `cmd/offline-bundle` creates a bundle from files already on disk. It does not download or resolve tool archives.
- The client trusts only bundles signed by the key pinned in that build. A bundle signed by another key fails signature verification.
- Local archives and bundle payloads are still extracted with the catalog's archive limits and path-safety checks.

If a payload is rejected, check the catalog version and platform first, then confirm the file is unmodified and regular. See [troubleshooting](troubleshooting.md) and [security](security.md).
