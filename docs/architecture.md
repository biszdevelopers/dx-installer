# Architecture

DX consists of a static release origin, a short-lived Go application, an embedded declarative catalog, and existing operating-system package managers or verified direct sources. There is no provisioning backend, database, package proxy, telemetry endpoint, or user account system.

## Runtime flow

1. `cmd/bootstrap` loads the embedded catalog and detects OS, architecture, distribution, shell, installed managers, region preference signals, and existing tool state.
2. `internal/detection` checks declared executables on `PATH` and a bounded set of standard locations with bounded version commands. It queries supported package databases with timeouts and output limits; an installed package without a discoverable executable remains unknown.
3. `internal/tui` presents the machine state, catalog, profiles, source options, and a dry-run plan. A line-oriented terminal flow is available when Bubble Tea cannot render.
4. `internal/planning` expands common and platform-specific dependency edges in deterministic topological order. Healthy and unknown existing installations are preserved; broken, partial, conflicting, unsupported, and un-installable selections block execution. Source choices and all installation metadata are included in plan approval.
5. After explicit approval, DX rescans inventory. If the plan has changed, it returns for review. Package-manager commands are typed argument arrays. Independent direct artifacts are downloaded and hash-verified with three concurrent workers by default; the user can configure one to eight workers and a per-source timeout from one second to 24 hours. Archives are then extracted and installed in dependency order. Registry installs use exact catalog versions and temporary caches. Offline bundles are verified before their artifacts enter the plan.
6. Bounded, non-mutating package-manager metadata queries and safe dry-run commands preview candidate versions and package operations when the manager supports them. DX does not explicitly refresh repositories; source-backed queries may contact configured sources, and the plan discloses when a manager cannot provide a reliable complete transaction. Approved package-manager transactions and installation operations run one at a time, preventing overlapping transactions and toolchain modifications. Failed dependencies skip only their dependents; unrelated work continues. DX verifies results by rescanning executable versions and architecture where available.
7. The CLI removes its unique temporary workspace on exit. The selected tools remain installed; temporary bootstrap files, downloads, and registry caches are cleaned up.

```text
embedded YAML catalog
        |
        v
detection.Scan  -->  planning.BuildWithOptions  -->  installation.Session
   (inventory)           (items, sources)                (one item at a time)
        ^                       |                              |
        |                       v                              v
        +------------ sources / artifacts / registry ----> detection.Scan
                        (download, verify, extract)         (verification)
```

## Package map

| Package | Path | Responsibility |
| --- | --- | --- |
| Tool domain | `internal/domain/tool` | Manifest types, identifiers, platforms, managers, scopes, artifact limits, and validation. |
| Catalog | `internal/catalog` | Strict YAML decoding, embedded tools and profiles, dependency graph validation, and explicit selection import/export. |
| Platform | `internal/platform` | OS, architecture, shell and distribution detection, plus Windows process-PATH refresh. |
| Package-manager adapters | `internal/adapters/packagemanager` | Detection, typed command construction, process execution, and package inventory queries for WinGet, Scoop, Chocolatey, Homebrew, MacPorts, APT, DNF, YUM, Pacman, Zypper, APK, FreeBSD `pkg`, Android SDK tools, and Espressif EIM. |
| Registry adapters | `internal/adapters/registry` | Exact-version npm, PyPI, Go module, and Cargo installers with temporary cache locations. |
| Detection | `internal/detection` | Executable and supported package-database inventory with bounded output, timeouts, architecture checks, and diagnostics. |
| Planning | `internal/planning` | Selection closure, dependency ordering, preservation, source choice, install paths, PATH disclosures, and blockers. |
| Sources | `internal/sources` | HTTPS validation, bounded retries and redirects, regional fallback, SHA-256 verification, and local archive copies. |
| Artifacts | `internal/artifacts` | Bounded ZIP, tar.gz, tar.xz, and 7z extraction with path and link safety checks, temporary staging, and typed vendor setup actions. |
| Offline | `internal/offline` | Signed, platform-specific bundle creation and validation against catalog pins and the embedded Ed25519 key. |
| PATH configuration | `internal/pathconfig` | Duplicate-safe user PATH planning and explicit persistent changes. |
| Installation | `internal/installation` | Serialized execution, results, verification state, and dependency failure handling. |
| Temporary workspace | `internal/temporary` | Unique temporary workspace lifecycle. |
| Security | `internal/security` | Ed25519 release verification, safe checksum filenames, and key handling. |
| Release | `internal/release` | Cross-builds, architecture checks, script generation, checksums, signing, and local release verification. |
| Terminal UI | `internal/tui` | Bubble Tea screens and the line-oriented fallback used when the renderer is unavailable. |

## Catalog loading and validation

`internal/catalog/catalog.go` embeds `data/tools/*.yaml` and `data/profiles/*.yaml` with `//go:embed`. `Load` does the following for every file:

- Decodes YAML with `yaml.Decoder` and `KnownFields(true)`, so a field that is not declared on the Go struct is an error.
- Rejects a second YAML document in the same file.
- Calls `tool.Manifest.Validate` for each tool and `validateProfile` for each profile.
- Requires the category to match `^[a-z][a-z0-9-]*(\.[a-z][a-z0-9-]*)+$`.
- Rejects duplicate tool IDs and duplicate profile IDs.
- Runs `validateGraph` over the whole catalog: unknown dependencies, unknown conflicts, unknown `provided_by` tools, unknown platform alternatives, unsupported dependency/alternative architecture pairs, registry installers without their runtime dependency, and dependency cycles per operating system.
- Sorts tool and profile IDs so iteration order is deterministic.

The JSON Schemas in `internal/catalog/schema/` describe the same shape for editors and documentation. The Go loader does not evaluate them; runtime validation is the stricter source of truth. Every YAML file is embedded at build time, so the catalog cannot change after the binary is built. The field-level reference is in [Manifest authoring](manifest-authoring.md).

`go run ./cmd/catalog-check` loads the embedded catalog through the same `Load` path and prints `Validated N tools, M profiles, and P platform/architecture install paths.` With `-matrix` it additionally reports, for Windows, macOS, and Linux on amd64 and arm64, how many tools have a direct route, a declared native alternative, or no route.

## Inventory and detection

`internal/detection/inventory.go` builds an `Inventory` containing the platform, detected package managers, one `Tool` entry per catalog ID, and warnings.

### Tool states

| State | Meaning |
| --- | --- |
| `missing` | No declared executable was found and no relevant package record exists. |
| `healthy` | Every discovered executable answered its version command successfully. |
| `outdated` | Defined for planning, but inventory does not produce it from version comparison. |
| `broken` | Executables were found but none produced a healthy version response. |
| `partial` | Some instances are healthy and some are not, or some are unknown. |
| `conflicting` | A discovered binary's architecture does not match the host architecture. |
| `unsupported` | The OS/architecture is not declared, or BSD is not FreeBSD. |
| `unknown` | The tool could not be verified, for example a package exists without an executable, a manager query was uncertain, or output was empty. |

### Search paths

The search list is the process `PATH`, a bounded set of known executable directories, and any additional directories supplied by the caller. On Windows the process PATH is refreshed from the user and machine registry first, so a just-finished installation is visible. Known directories include common JDK, Python, Node version-manager, Scoop, Homebrew Cellar, Android SDK, Cargo, Go, and DX user-install locations. Glob-discovered installation directories are capped at `maxDiscoveredInstallDirectories = 512` and cached per environment key. DX does not scan the entire disk.

Up to `min(8, len(tools))` manifests are scanned concurrently. For each executable name, DX searches the directories for platform-appropriate candidates (`name`, `name.exe`, `name.com`, `name.cmd`, `name.bat` on Windows) and requires a regular file that is executable on Unix.

### Version probing

- Each version command runs with a 10-second timeout.
- stdout and stderr are each bounded to 8192 bytes, and diagnostic text is sanitized and truncated to 240 characters.
- `@DEVNULL@` in `version_args` is replaced with `os.DevNull`; `@ESPRESSIF-TOOLS@` is replaced with `<home>/.espressif/tools`.
- A non-zero exit marks the instance `broken`.
- Empty output after success marks it `unknown`.
- If `health_pattern` is set, the output must match the regular expression. The first capture group, when present and non-empty, becomes the version; otherwise the whole match is used. A non-match marks the instance `missing` with the diagnostic "the executable is available but does not report the required tool capability".
- Where the binary format is recognized, the detected architecture is compared with the host. A mismatch sets the state to `conflicting`.

Manifests with an artifact `version_file` are additionally checked through that marker file in bounded install roots, including `ZEPHYR_SDK_INSTALL_DIR` when set. A version file that is missing, a symlink, non-regular, oversized (over 128 bytes), or not a valid artifact version produces an `unknown` instance.

Package inventory comes from the detected managers. A manifest's installer package is matched against installed packages by manager and case-insensitive package ID. If a manager query fails or is uncertain, affected tools stay `unknown` rather than `missing`. Platform and live-coverage limits are summarized in [Platform support](platform-support.md).

## Planning

`internal/planning/plan.go` builds a `Plan` from the catalog, the current inventory, the selected IDs, and `Options` (preferred manager, regional fallback, custom sources, offline archives, registry overrides, native alternatives).

### Selection closure and order

`dependencyOrder` performs a depth-first traversal of `DependenciesFor(os)` (common dependencies plus platform dependencies for the current OS), sorting dependency IDs at each node. A node is appended after its dependencies, so the closure is dependency-first. Cycles and unknown references are errors. Selected IDs are sorted before traversal, making the order deterministic.

### Plan item actions

| Action | When |
| --- | --- |
| `install` | The tool is missing and a source was selected. |
| `preserve` | An existing installation is healthy, outdated, unknown, broken, partial, or conflicting. |
| `provided` | The tool is missing but its `provided_by` dependency is installed earlier in the same plan. |
| `skip` | Declared as a plan action constant but not assigned by planning; dependents of a failed install are marked skipped in the installation results instead. |

State handling:

- `healthy` and `outdated`: preserved and reported as already satisfied.
- `unknown`: preserved with a warning.
- `broken`, `partial`, `conflicting`: preserved, with a blocking issue stating that manual review is required.
- `unsupported` or an OS/arch not declared: blocking.
- `missing` with `provided_by`: `provided` if the provider is an `install` item in the plan; otherwise blocking.
- `missing` otherwise: an install item, or blocking when no route exists.

### Source selection for a missing tool

1. A custom HTTPS source or an offline archive, when supplied, requires a catalog artifact for this OS/architecture.
2. A registry override for an ecosystem the manifest declares on this OS.
3. The first package-manager installer available in manager order, preferring user then system scope within each manager.
4. A catalog artifact for this OS/architecture when no manager is available.
5. The first declared registry installer when no manager or artifact is available.
6. Otherwise a blocking issue: no supported installer and no verified archive.

Manager order is the detection order, with Android SDK or Espressif EIM appended only when their special tools are in the closure, and the `--manager` preference moved to the front when it was detected.

### Conflicts, provided-by, and alternatives

- A conflict blocks when the conflicting tool is also in the selection closure, or when it exists on the machine in any state other than missing or unsupported. Both directions of a pair are reported once.
- `provided_by` is a catalog relationship: the provider must be a declared dependency, the provided tool cannot declare installers, and the provider must support every declared platform. At planning time the provided item is only added when the provider will actually install.
- `platform_alternatives` describe a different native tool for an OS/architecture the requested tool does not support. When the alternative is in the plan, its name is annotated and a warning carries the declared reason. Alternatives do not make the original tool supported.

### Transaction preview

`PreviewPackageTransactions` runs bounded, non-mutating metadata queries for package-manager items. Different managers may run in parallel with up to three workers, but calls to the same manager are serialized because tools such as apt, dnf, and pacman take locks and WinGet/Homebrew metadata queries are unsafe when concurrent. In `cmd/bootstrap plan` the preview context is limited to 20 seconds. Registry items receive their catalog version as a candidate and a disclosure that registry dependencies and changes were not simulated.

## Installation

`internal/installation/session.go` executes an approved plan.

| Result state | Meaning |
| --- | --- |
| `installed_and_verified` | The operation ran and the rescan found a healthy executable. |
| `already_satisfied` | A preserved healthy/outdated tool, or a provided tool verified through its dependency. |
| `preserved` | An existing installation was left unchanged but was not healthy/outdated. |
| `skipped` | A dependency did not succeed, or the user cancelled. |
| `failed` | The tool was not found after the operation. |
| `partially_installed` | The tool exists but is not healthy, or verification passed while a persistent PATH update failed. |

`NewSession` refuses a blocked plan or an empty plan. `Next` returns install and provided items one at a time; an item whose dependency has no successful result is skipped with a diagnostic naming the dependency. `RecordProvided` verifies that the provider actually supplied a healthy executable. `Record`/`RecordWithDetails` store the post-install detection state, version, path, digest, PATH changes, and diagnostics. `Cancel` marks unstarted items as skipped. The caller runs the items serially, so package-manager transactions and toolchain modifications never overlap.

## Archives, install layout, and PATH

### Archive limits

| Limit | Value | Source |
| --- | --- | --- |
| Default maximum entries | 100,000 | `internal/artifacts/archive.go` |
| Default maximum expanded bytes | 2 GiB | `internal/artifacts/archive.go` |
| Manifest `max_expanded_bytes` cap | 32 GiB | `internal/domain/tool/manifest.go` |
| Manifest `max_download_bytes` cap | 8 GiB | `internal/domain/tool/manifest.go` |
| xz dictionary cap | 64 MiB | `internal/artifacts/archive.go` |
| Default concurrent downloads | 3 | `internal/artifacts/install.go` |
| Maximum concurrent downloads | 8 | `internal/artifacts/install.go` |
| Default download timeout | 10 minutes | `internal/artifacts/install.go` |
| Maximum download timeout | 24 hours | `internal/artifacts/install.go` |

### Extraction safety

`ExtractWithContext` requires an empty, real destination directory and a safe archive root. Formats are tar.gz, tar.xz, zip, and 7z. It rejects absolute or backslash paths, NUL bytes, non-canonical or traversing paths, entries outside the declared root, duplicate paths, and Windows reserved device names. ZIP entries that are symlinks are rejected; tar supports directories, regular files, and symlinks; other tar entry types are rejected. Symlink targets must be relative, stay inside the root, and no later entry may descend through a symlink. The declared root must appear in the archive. Regular files are written `0644`, or `0755` when the source carried any execute bit, and are created exclusively.

### Install layout

`InstallationPath` in `internal/artifacts/install.go` computes the versioned target:

| Platform | Path |
| --- | --- |
| Windows | `%LOCALAPPDATA%\Programs\<tool-id>\<version>` (falls back to `<home>\AppData\Local`) |
| macOS, Linux, FreeBSD | `<home>/.local/opt/<tool-id>/<version>` |
| Windows, Zephyr SDK | `<home>\zephyr-sdk-<version>` |
| macOS/Linux/FreeBSD, Zephyr SDK | `<home>/.local/opt/zephyr-sdk-<version>` |

Installation refuses to replace an existing versioned target. The archive is extracted into a staging directory next to the target, optionally wrapped in `install_subdirectory`, and published with a platform-specific no-replace move (Windows `MoveFile`; `renameat2` with `RENAME_NOREPLACE` on Linux). The typed `zephyr-sdk-setup` action runs the bundled vendor setup script (`setup.sh -t arm-zephyr-eabi -h`, or `setup.cmd /t arm-zephyr-eabi` on Windows) with a two-hour timeout; on Windows it requires 7-Zip.

### PATH configuration

`internal/pathconfig/path.go` plans PATH changes before approval and applies them only after installation.

| Platform or shell | Persistent target |
| --- | --- |
| Windows | Current-user PATH in the environment registry, via `[Environment]::SetEnvironmentVariable(..., 'User')` |
| bash on macOS | `~/.bash_profile` |
| bash on Linux | `~/.bashrc` |
| zsh | `~/.zshrc` |
| fish | `~/.config/fish/conf.d/dx-bootstrap-path.fish` |
| sh, dash, ash | `~/.profile` |
| unknown shell | Manual command shown in the plan |

Directories already on the process PATH or repeated within the same plan are skipped; comparison is case-insensitive on Windows. Each persisted block is wrapped in markers derived from the SHA-256 of the cleaned directory (`# developers-club-dx PATH <16 hex chars>` with `begin` and `end`), so an already configured directory is detected and not appended twice. If a startup file exists but is not a regular file, or cannot be read, the plan falls back to a manual command. After persistence, the directories are also added to the current process PATH so post-install verification can find the new executable.

## Source and integrity boundary

The catalog is compiled into the release executable. Package-manager installs rely on the manager's configured repositories. Direct artifact sources are selected per tool and platform: official publisher URLs are default; an explicitly selected policy can allow catalog-declared regional fallback; a user may provide a custom HTTPS URL or local archive for a catalog-pinned artifact. Every direct payload must match its embedded SHA-256. The supported Go, Android command-line tools, and Zephyr SDK archives publish checksums but no detached publisher signatures, so DX cannot independently verify signatures for those archive payloads. Registry overrides apply only to manifests with a matching ecosystem installer and do not modify persistent registry configuration. Signed offline bundles bind a platform, tool IDs, versions, hashes, and size limits to metadata signed by the key pinned in the client.

The regional policy uses local locale and time-zone signals only; it does not geolocate the network. The current catalog has digest-pinned HUST regional mirrors for every declared Go archive (Windows amd64/arm64, macOS amd64/arm64, Linux amd64/arm64, and FreeBSD amd64). Regional mirror coverage remains partial: Android SDK Command-Line Tools and Zephyr SDK have no verified mirror entry and use official URLs only. Direct archives, registry installers, and package-manager mappings are independently declared per manifest; a feature being implemented does not mean it is available for every tool/platform pair.

## Release boundary

`cmd/release` consumes an Ed25519 key and an HTTPS origin, which may include a project-site path such as `/dx-installer`. It writes immutable local `releases/vX.Y.Z` directories. Generated entry scripts download only the versioned bootstrap executable, verify its pinned SHA-256 before execution, forward arguments and exit status, and remove their temporary files. The client embeds the release public key through a linker setting.

The active distribution channel is GitHub Pages, which serves the signed release over HTTPS for free. `deployment/server/Caddyfile` and the SSH deployment scripts are retained in the repository for an optional VPS channel: Caddy serves static files with no-store response headers and discards access logs, and the script validates a signed release before atomically publishing it and switching `current`. That channel is not wired into the release workflow. Tool downloads and package-manager traffic do not pass through any DX server. No production endpoint or credential is included here.

## Boundaries and remaining limits

Inventory is deliberately bounded and can miss nonstandard install locations. Health checks currently confirm declared version commands rather than exercising each tool's build or runtime functionality. Package-manager mappings are broader than live integration coverage: the CI workflow exercises Ninja through APT, DNF, YUM, Pacman, Zypper, APK, and FreeBSD `pkg`; SQLite through Chocolatey; 7-Zip through WinGet and Scoop on Windows amd64; and actionlint through Homebrew on macOS arm64. Other manager/tool combinations are not claimed as live-tested. FreeBSD amd64 is the only supported BSD install target; other BSD systems are detected but have no catalog install adapter.

The catalog is embedded rather than updated remotely. The currently supported archive families do not publish detached signatures for their archive payloads; DX verifies their catalog-pinned SHA-256 digests. Inventory does not perform arbitrary filesystem-wide discovery. TUI automated coverage includes golden snapshots for all eight screens, per-screen resize bounds, Unicode display width, ASCII fallback, source-plan invalidation, fallback behavior, and environment-search fuzzing.
