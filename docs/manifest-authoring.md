# Manifest authoring

Tool manifests are embedded YAML files under `internal/catalog/data/tools/`. Profiles live in `internal/catalog/data/profiles/`. The canonical JSON Schema is `internal/catalog/schema/tool.schema.json` (profiles: `internal/catalog/schema/profile.schema.json`), but the Go loader does not evaluate it. Runtime validation is stricter and is performed by `internal/domain/tool.Manifest.Validate`, `internal/catalog.Load`, and `Catalog.validateGraph`.

## Validation layers

A manifest passes through these layers, in order:

1. Strict YAML decoding in `internal/catalog/catalog.go`: `KnownFields(true)` rejects any key not declared on the Go struct, and a second YAML document in the same file is rejected.
2. `tool.Manifest.Validate` in `internal/domain/tool/manifest.go`: required values, patterns, enum membership, cross-field consistency, and per-platform route availability.
3. Catalog checks: the dotted category pattern, duplicate IDs across files, and `validateGraph` for dependency, conflict, provider, alternative, registry-runtime, and cycle integrity.
4. Profile checks for every file in `data/profiles/`: schema version, ID pattern, required text, non-empty tool list, known tools, and no duplicates.

`go run ./cmd/catalog-check` runs layers 1-4 over the embedded catalog. It prints `Validated N tools, M profiles, and P platform/architecture install paths.` and exits non-zero on the first error. The `-matrix` flag adds a Windows/macOS/Linux amd64/arm64 route report.

## Top-level fields

| Field | YAML type | Required | Rules |
| --- | --- | --- | --- |
| `schema_version` | integer | yes | Must be `1`. |
| `id` | string | yes | `^[a-z][a-z0-9-]{0,63}$`; unique across the catalog. |
| `name` | string | yes | Non-empty display name. |
| `category` | string | yes | Dotted lowercase, e.g. `go.runtime`; `^[a-z][a-z0-9-]*(\.[a-z][a-z0-9-]*)+$` with at least two segments. |
| `description` | string | yes | Non-empty. |
| `tags` | string array | no | Documented as unique non-empty strings in the schema; the Go validator does not inspect their contents. |
| `version` | object | yes | See below. |
| `executables` | string array | yes | At least one; each `^[A-Za-z0-9_.+-]+$` and not `.` or `..`. |
| `version_args` | string array | yes | At least one; see below. |
| `health_pattern` | string | no | Must compile as a regular expression. |
| `dependencies` | string array | no | Catalog IDs; no self reference, no duplicates. |
| `platform_dependencies` | map of OS to string array | no | Each key must be a declared platform; each list non-empty; no self reference or duplicates. |
| `provided_by` | string | no | Another catalog ID; see [Provided-by](#provided-by). |
| `conflicts` | string array | no | Catalog IDs that must exist. |
| `platforms` | map of OS to architecture array | yes | At least one OS; architecture values `amd64`, `arm64`, `386`, `arm`, `riscv64`; non-empty and unique. |
| `platform_alternatives` | map of OS to alternative array | no | See [Platform alternatives](#platform-alternatives). |
| `installers` | installer array | no | At least one route overall is required. |
| `registry_installers` | registry installer array | no | At least one route overall is required. |
| `artifacts` | artifact array | no | At least one route overall is required. |

`schema_version`, `id`, `name`, `category`, `description`, `version`, `executables`, `version_args`, and `platforms` are always required. In addition, a manifest must declare at least one of `installers`, `registry_installers`, `artifacts`, or `provided_by`, and every declared OS/architecture pair must be reachable through one of those routes.

## Version, executables, and version arguments

```yaml
version:
  channel: stable
  upgrade_policy: never_automatically
executables: [go]
version_args: [version]
```

- `version.channel` is a free-form non-empty string describing the upstream channel (for example `stable` or `bundled-with-nodejs-lts`).
- `version.upgrade_policy` must be exactly `never_automatically`. DX does not upgrade installed tools on its own.
- `version_args` are passed directly to the executable as an argument array, without a shell.
- Each argument must match `^[A-Za-z0-9-][A-Za-z0-9._=:+/?-]*$` or be the token `@DEVNULL@` or `@ESPRESSIF-TOOLS@`.
- `@DEVNULL@` resolves to `os.DevNull`; `@ESPRESSIF-TOOLS@` resolves to `<home>/.espressif/tools`.
- The arguments `-c`, `--command`, `--eval`, `-e`, `/c`, `-Command`, and `-EncodedCommand` are rejected because they can execute code or open a shell.
- `health_pattern`, when set, is matched against combined version output. The first capture group (if non-empty) is used as the version string; otherwise the whole match is used. A non-match marks the tool as not providing the required capability.

## Installers

Package-manager installers have this shape:

```yaml
installers:
  - platform: linux
    manager: apt
    package_id: golang-go
    scope: system
    source: configured-apt-repositories
```

| Field | Required | Rules |
| --- | --- | --- |
| `platform` | yes | `windows`, `macos`, `linux`, or `bsd`; must be declared in `platforms`. |
| `manager` | yes | One of the managers in the table below. |
| `package_id` | yes | `^[A-Za-z0-9][A-Za-z0-9._+@/-]{0,127}$`, with manager-specific exceptions. |
| `kind` | no | `package`, or `cask` only for Homebrew. |
| `scope` | yes | `user` or `system`; must be allowed for the manager. |
| `source` | yes | Non-empty label naming the repository or feed, e.g. `homebrew-core`. |
| `architectures` | no | Subset of the architectures declared for this platform; unique. Omitted means all declared architectures. |
| `path_entries` | no | Only for Homebrew or Android SDK installers; safe relative paths; unique. |
| `workloads` | no | Only WinGet `Microsoft.VisualStudio.BuildTools`, exactly `[Microsoft.VisualStudio.Workload.VCTools]`. |
| `approximate_size` | no | Integer 0 to 1 GiB (`1073741824`). |
| `size_estimate_note` | no | Single line, at most 256 characters; cannot accompany a positive `approximate_size`. |

Manager support:

| Manager | Platforms | Allowed scopes |
| --- | --- | --- |
| `winget` | windows | user, system |
| `scoop` | windows | user |
| `chocolatey` | windows | system |
| `homebrew` | macos, linux | user |
| `macports` | macos | system |
| `apt`, `dnf`, `yum`, `pacman`, `zypper`, `apk` | linux | system |
| `freebsd-pkg` | bsd | system |
| `android-sdk` | windows, macos, linux | user |
| `espressif-eim` | windows, macos, linux | user |

Package identifier exceptions:

- `android-sdk`: `platform-tools`, `emulator`, or `build-tools;<major>.<minor>[.<patch>]`.
- `espressif-eim`: an exact EIM version such as `v5.1.2` (`^v[0-9]+\.[0-9]+(\.[0-9]+)?$`).
- WinGet `Microsoft.VisualStudio.BuildTools` must declare the C++ workload.

Only one installer may exist for a given platform/manager pair. At planning time DX prefers a manager earlier in the detected order and, within a manager, user scope before system scope.

## Registry installers

```yaml
registry_installers:
  - platform: windows
    ecosystem: npm
    package_id: typescript
    version: 7.0.2
    scope: user
    source: https://registry.npmjs.org/
```

| Field | Required | Rules |
| --- | --- | --- |
| `platform` | yes | Declared platform. |
| `ecosystem` | yes | `npm`, `pypi`, `go-modules`, or `cargo`. |
| `package_id` | yes | Validated per ecosystem (below). |
| `version` | yes | Exact version, `^[A-Za-z0-9][A-Za-z0-9.+_-]{0,63}$`. |
| `scope` | yes | Must be `user`. |
| `source` | yes | HTTPS URL without credentials or fragment. |

Package identifier rules per ecosystem:

| Ecosystem | Rule |
| --- | --- |
| `npm` | Scoped or unscoped npm name, lowercase, e.g. `typescript` or `@scope/name`. |
| `pypi` | Distribution name with an optional extras list, e.g. `ruff` or `package[extra]`. |
| `go-modules` | The general package pattern, and it must not contain `@`. |
| `cargo` | `^[A-Za-z0-9][A-Za-z0-9_-]{0,127}$`. |

Only one registry installer may exist per platform/ecosystem pair. The catalog graph additionally requires the ecosystem runtime as a declared dependency for that platform: `nodejs-lts` for npm, `uv` for PyPI, `go` for Go modules, and `rustup` for Cargo. A registry override from the command line is accepted only when that runtime tool is in the selected closure.

## Artifacts

```yaml
artifacts:
  - platform: linux
    architecture: amd64
    version: 1.27.3
    url: https://go.dev/dl/go1.27.3.linux-amd64.tar.gz
    regional_url: https://mirrors.hust.edu.cn/golang/go1.27.3.linux-amd64.tar.gz
    sha256: 65efbc80fdc1fa2cd2631cad5b481777a68e8725f34e89f50fc6ac714e379b40
    approximate_size: 67000000
    format: tar.gz
    archive_root: go
    path_entries: [bin]
    allowed_redirect_hosts: [dl.google.com]
```

| Field | Required | Rules |
| --- | --- | --- |
| `platform`, `architecture` | yes | Must be declared together in `platforms`; only one artifact per pair. |
| `version` | yes | Safe exact version, `^[A-Za-z0-9][A-Za-z0-9.+_-]{0,63}$`. |
| `url` | yes | HTTPS URL without credentials or fragment. |
| `regional_url` | no | Same rules as `url`; must serve the same pinned payload digest. |
| `sha256` | yes | Exactly 64 hexadecimal characters. |
| `approximate_size` | no | 0 to 8 GiB. |
| `size_estimate_note` | no | Single line, at most 256 characters; cannot accompany a positive `approximate_size`. |
| `max_download_bytes` | no | 0 to 8 GiB; when both are set it must be at least `approximate_size`. |
| `max_expanded_bytes` | no | 0 to 32 GiB. |
| `format` | yes | `tar.gz`, `tar.xz`, `zip`, or `7z`. |
| `archive_root` | yes | Safe canonical relative path; `.` means the archive itself is the root. |
| `install_subdirectory` | no | Safe relative path to wrap the extracted tree in. |
| `version_file` | no | Safe relative path to a marker file used for detection. |
| `post_install_action` | no | Only `zephyr-sdk-setup`, only for tool ID `zephyr-sdk`, and only with `version_file`. |
| `installation_note` | no | Single line, at most 256 characters. |
| `path_entries` | no | Safe relative paths under the install directory; unique. |
| `allowed_redirect_hosts` | no | Host names only: non-empty, trimmed, no `/ : @ ? # *`. |

"Safe relative path" here means `.` or a non-empty path that is already canonical (`path.Clean` equals the value), is not absolute, contains no backslash, `:` or NUL, is not `..`, and does not start with `../`.

## Dependencies and conflicts

- `dependencies` lists prerequisites shared by every operating system.
- `platform_dependencies` lists prerequisites for specific declared operating systems only.
- Both lists are merged by `DependenciesFor(os)`, which drives closure expansion, installation order, and the catalog's architecture check: each dependency must support every declared architecture of the dependent tool on that OS.
- A dependency may not reference the tool itself, repeat within the same list, or repeat a common dependency inside `platform_dependencies`.
- `conflicts` names catalog tools that cannot be selected or present together. Planning blocks when the conflict is in the selection closure or already installed in any state other than `missing` or `unsupported`.
- The catalog rejects unknown dependency, conflict, provider, and alternative IDs, and it rejects dependency cycles separately for Windows, macOS, Linux, and BSD.

## Provided-by

`provided_by` declares that another tool ships this tool's executable:

```yaml
id: npm
executables: [npm]
version:
  channel: bundled-with-nodejs-lts
  upgrade_policy: never_automatically
dependencies: [nodejs-lts]
provided_by: nodejs-lts
platforms:
  windows: [amd64, arm64]
  macos: [amd64, arm64]
  linux: [amd64, arm64]
```

Rules:

- The provider must be a different tool and must be declared as a dependency somewhere in the manifest (common or platform-specific).
- A provided tool cannot declare `installers`, `registry_installers`, or `artifacts`.
- The provider must support every OS/architecture the provided tool declares.
- At planning time the item is added as `provided` only if the provider will be installed in the same plan; otherwise it is blocking. After installation, the provider's actual executable state is rescanned and recorded.

## Platform alternatives

`platform_alternatives` names a different native tool when the requested tool does not support an OS or architecture:

```yaml
platform_alternatives:
  windows:
    - tool_id: powershell
      reason: PowerShell scripts provide native Windows automation but do not run Ansible playbooks.
```

Rules:

- `tool_id` must exist, differ from this tool, and be unique within the OS list.
- `reason` is required: one line, 1 to 256 characters, no leading or trailing whitespace, no CR, LF, or NUL.
- `architectures` must list only architectures this manifest does not support on that OS. If the OS is declared in `platforms` and the list is omitted, validation fails because the unsupported architectures must be explicit.
- The catalog verifies that the alternative tool supports each named architecture; when the list is empty it checks `amd64` and `arm64`.
- Alternatives are disclosed as warnings when used in a plan and do not make the original tool supported.

## Profiles

Profiles are YAML files under `internal/catalog/data/profiles/`:

```yaml
schema_version: 1
id: example-profile
name: Example profile
description: Minimal profile used in this guide.
tools: [example-formatter]
```

| Field | Required | Rules |
| --- | --- | --- |
| `schema_version` | yes | Must be `1`. |
| `id` | yes | `^[a-z][a-z0-9-]{0,63}$`; unique. |
| `name` | yes | Non-empty. |
| `description` | yes | Non-empty. |
| `tools` | yes | At least one ID; every ID must exist; no duplicates. |

Applying a profile changes the selection only. It does not install anything.

## Complete example

The following manifest uses a package manager on Windows and both a package manager and a pinned archive on Linux. Every field name below exists in the schema, and every platform/architecture pair has a route.

```yaml
schema_version: 1
id: example-formatter
name: Example Formatter
category: formatting.example
description: Formats example source files from the command line.
tags: [formatting, example]
version:
  channel: stable
  upgrade_policy: never_automatically
executables: [example-fmt]
version_args: [--version]
dependencies: []
conflicts: []
platforms:
  windows: [amd64, arm64]
  linux: [amd64]
installers:
  - platform: windows
    manager: winget
    package_id: Example.Formatter
    scope: user
    source: winget
  - platform: linux
    manager: apt
    package_id: example-formatter
    scope: system
    source: configured-apt-repositories
artifacts:
  - platform: linux
    architecture: amd64
    version: 2.1.0
    url: https://downloads.example.com/example-formatter/2.1.0/example-formatter-2.1.0-linux-amd64.tar.gz
    sha256: 0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
    approximate_size: 12000000
    max_download_bytes: 15000000
    max_expanded_bytes: 40000000
    format: tar.gz
    archive_root: example-formatter-2.1.0
    path_entries: [bin]
    allowed_redirect_hosts: [cdn.example.com]
```

Why it is valid: the category has two dotted lowercase segments; the WinGet installer covers both declared Windows architectures because it omits `architectures`; the APT installer covers Linux amd64; the artifact repeats the same declared Linux amd64 pair; the digest is 64 hexadecimal characters; `approximate_size` does not exceed `max_download_bytes`; and `archive_root` and `bin` are canonical relative paths. The URL and digest are placeholders for this guide; a real manifest must use verified publisher data.

To test a new manifest, place it in `internal/catalog/data/tools/` and run `go run ./cmd/catalog-check`. The checker validates only the embedded catalog, so a file outside that directory is not checked.

## Common validation failures

| Message fragment | Cause |
| --- | --- |
| `field ... not found` | An unknown YAML key, or a misspelled field. |
| `platform ... has no compatible installer, registry package, or verified archive` | A declared OS/architecture pair has no route. |
| `installer ... has an invalid platform, manager, or package identifier` | Manager/platform mismatch or a bad package ID pattern. |
| `manager ... cannot use ... scope` | For example `scoop` with `system`, or `apt` with `user`. |
| `requires declared dependency ...` | A registry installer without its runtime tool in `dependencies` for that platform. |
| `references unknown dependency` | A dependency, conflict, provider, or alternative ID that is not in the catalog. |
| `dependency cycle on ...` | A cycle after platform-specific dependencies are merged. |
| `tool ... is provided by ... which does not support ...` | A provider missing a platform the provided tool declares. |
| `must declare a safe archive root` | Absolute, non-canonical, backslash, or traversing `archive_root`. |

After changing the catalog or validation code, run `go run ./cmd/catalog-check`, `go test ./...`, and `go vet ./...`. See [Adding a tool](adding-tools.md) for the end-to-end workflow.
