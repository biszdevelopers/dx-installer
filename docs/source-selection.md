# Package managers and download sources

DX installs each selected tool through one route: an existing package manager, a direct catalog-pinned archive, or an exact-version registry installer. The Sources screen and the matching CLI flags configure that choice for a reviewed plan. DX never installs a package manager, adds a repository, or changes a package manager's persistent configuration.

This page documents how a route is chosen, how source overrides interact, and how downloads are verified. Regional signal detection is covered in [regional behavior](regional-support.md); signed bundles and local archives in [offline installation](offline-installation.md).

## How a route is chosen

Planning walks the selected tools plus their dependencies in dependency order. For each tool:

1. An existing healthy or outdated installation is preserved.
2. An existing installation that cannot be verified is preserved with a warning.
3. An existing broken, partial, or conflicting installation is preserved and blocks the plan; DX will not replace it.
4. A missing tool is planned as follows:
   1. A custom source or offline archive for the tool, if given. This requires a catalog artifact for the platform and architecture, and the two options cannot be combined.
   2. A registry override that matches a registry installer the tool declares for this platform. This takes precedence over package managers.
   3. The first detected package manager that declares a compatible installer, in detected order with any `--manager` preference moved to the front.
   4. A catalog-pinned direct archive, if one exists for this platform and architecture.
   5. The first registry installer the tool declares, in the order npm, PyPI, Go modules, Cargo, using the default registry URL unless overridden.
   6. Otherwise the plan is blocked: no supported installer and no verified archive.

The chosen route, source label, exact command arguments, integrity digest, install path, and any PATH change are shown before approval.

## Package managers

### Detection and preference

The Sources screen lists detected package managers. Selecting one prefers it when a selected tool declares a compatible installer for that manager; press `0` to clear the preference. `--manager <name>` applies the same preference to `plan` and `install`, and fails with `package manager "<name>" is not detected on this machine` when the named manager is not detected.

Preference reorders the manager list; it does not force a route. A preferred manager without a matching manifest entry is not used, and planning may use another detected manager that the tool declares. Package-manager trust and configured repositories remain the operating system's responsibility.

### WinGet

WinGet commands use the manifest's exact package ID and declared source name, and include `--no-upgrade`. DX does not verify that the configured WinGet source name points to an official publisher.

On Windows, inventory uses `winget export --output <temp> --include-versions --disable-interactivity` into a temporary directory:

- Prompts are disabled and no source agreements are accepted. A failure is reported as `WinGet export failed or requires an unaccepted source agreement`.
- The temporary export is limited to 8 MiB and 50,000 package records.
- Diagnostic output is bounded, and warnings or errors are treated as incomplete inventory (`WinGet export reported an incomplete inventory`).
- Affected tools remain unknown rather than being marked missing.

See Microsoft's [WinGet export documentation](https://learn.microsoft.com/en-us/windows/package-manager/winget/export) and [global output options](https://github.com/microsoft/winget-cli/blob/master/doc/windows/package-manager/winget/index.md).

### Metadata and transaction previews

Before approval, the plan queries candidate metadata and a transaction preview where the selected manager supports a safe read-only operation. Previews for different managers may run in parallel, but calls to the same manager are serialized because managers such as apt, dnf, and pacman take locks and WinGet or Homebrew metadata queries are unsafe when concurrent.

- WinGet uses `show` with interactivity disabled and does not accept source agreements.
- Chocolatey uses its no-op mode.
- Homebrew uses a dry run with automatic updates and cleanup disabled.
- Scoop and MacPorts report metadata and dependency information but cannot guarantee a complete transaction list.
- Android SDK component metadata may be read from configured sources.

Each query is bounded, and the plan discloses when proposed package operations remain uncertain. Source-backed queries may use the configured package source, but DX does not run an explicit repository refresh. Package-manager metadata can change before installation, so the plan includes a notice to review each preview and the manager's live confirmation.

## Direct artifact sources

Only tools with a platform-specific artifact in the embedded catalog can use direct archive sources. Each download is checked against its catalog-pinned SHA-256 digest, then extracted to a user-level installation location. Archive extraction enforces expanded-size and entry limits and rejects unsafe paths and links.

For an artifact download, DX builds the candidate list as follows:

- The official catalog URL is always the first candidate.
- A custom URL, when given, replaces the official candidate entirely.
- The regional URL is appended only when fallback is allowed, no custom source is set, and the catalog declares one. It carries the same SHA-256 as the official artifact.

The versioned install target is `%LOCALAPPDATA%\Programs\<tool-id>\<version>` on Windows (or `<home>\AppData\Local\Programs\<tool-id>\<version>` when `LOCALAPPDATA` is unset) and `~/.local/opt/<tool-id>/<version>` on macOS, Linux, and BSD. Zephyr SDK uses `<home>\zephyr-sdk-<version>` on Windows and `~/.local/opt/zephyr-sdk-<version>` elsewhere. If that target already exists the plan is blocked with `the versioned user-level installation target already exists and will not be replaced`.

### Source policies

`--source-policy` accepts these values:

| Option | Behavior |
| --- | --- |
| `automatic` | Use region signals to decide whether a digest-pinned regional mirror may follow retryable official-source failures. This is the default. |
| `official-only` | Use only the official catalog URL. |
| `official-first` | Try official first and use an eligible verified mirror after retryable failures. |
| `mainland-china` | Explicitly select the same fallback order as `official-first`. |
| `global` | Do not use regional mirrors. |

`official-first` and `mainland-china` do not read local signals. `automatic` allows fallback only when the detected region is mainland China, and errors on conflicting signals unless every missing selected tool has an explicit non-mirror source. See [regional behavior](regional-support.md) for the signal rules and the exact conflict error.

No policy tries a mirror before the official URL.

### Custom HTTPS sources

`--custom-source tool-id=https://...` is repeatable for different tools. It must use HTTPS with a host and no credentials or fragment. The catalog SHA-256 remains mandatory, and the tool must have a catalog artifact for the platform.

- A custom URL replaces the official candidate for that tool; the regional candidate is not added.
- No allowed redirect hosts are configured for a custom source, so any redirect must stay on the same authority as the custom URL.
- Supplying both a custom source and an offline archive for the same tool blocks the plan with `choose either a custom HTTPS source or an offline archive, not both`.

### Offline archives

`--offline-archive tool-id=absolute-path` is repeatable for different tools. The path must be absolute and name an existing regular, non-symlink file. At install time DX copies it into a temporary workspace and verifies it against the catalog SHA-256 and size limit before extraction. Details are in [offline installation](offline-installation.md).

### Offline bundles

`--offline-bundle absolute-directory` loads a signed platform-specific bundle whose metadata and files match the pinned client key and embedded catalog. It is a single directory flag, not repeatable, and is resolved to an absolute path before loading. Bundle payloads are merged into the offline archive set for the plan. A tool cannot receive both a custom source and a bundle payload, and two different offline archives for the same tool are rejected. See [offline installation](offline-installation.md).

## Registry overrides

Tools that declare a registry installer use an exact catalog package version. `--registry ecosystem=https://...` overrides the registry for a supported ecosystem; repeat the flag for multiple ecosystems.

### Supported ecosystems and defaults

| Name | Ecosystem | Default registry URL | Runtime dependency |
| --- | --- | --- | --- |
| `npm` | npm | `https://registry.npmjs.org/` | `nodejs-lts` |
| `pypi` | PyPI | `https://pypi.org/simple` | `uv` |
| `go-modules` | Go modules | `https://proxy.golang.org` | `go` |
| `cargo` | Cargo | `https://index.crates.io/` | `rustup` |

The runtime dependency is a catalog invariant: the embedded catalog refuses to load if a registry installer's platform does not declare that dependency. At plan time the runtime tool must be in the selected dependency closure, otherwise the plan is blocked with `the selected registry ecosystem is not configured for this tool`.

### Validation

Each assignment must use `ecosystem=https://registry.example` with a non-empty ecosystem and value. DX rejects:

- An unsupported ecosystem name, reported as `registry for "<name>": unsupported registry ecosystem "<name>"`.
- A duplicate ecosystem: `registry for "<name>" was supplied more than once`.
- A URL that is not HTTPS, has no host, or contains credentials, a query, or a fragment: `registry URL must use HTTPS and contain no credentials, query, or fragment`.
- A URL containing a carriage return, line feed, or NUL: `registry URL contains a control character`.

A trailing slash is trimmed from accepted URLs.

### When an override applies

An override applies only to a selected, missing tool whose manifest declares a registry installer for the current platform with that ecosystem. If a tool declares several, the first declared matching installer is used. Registry routes take precedence over package-manager routes for missing tools, but not over custom or offline sources.

An override that no missing selected tool uses produces a warning: `registry override for "<ecosystem>" is unused because no missing selected tool uses it`.

Overrides are per invocation and appear in the plan. They do not edit npm, uv, Go, or Cargo configuration files.

### Commands and temporary caches

Registry installs run in a temporary directory created with `os.MkdirTemp("", "dx-registry-install-")`, restricted to mode 0700, and removed after the operation whether it succeeds or fails.

| Ecosystem | Executable and arguments | Environment set by DX |
| --- | --- | --- |
| npm | `npm install --prefix <installPath> --no-save --package-lock=false --no-audit --no-fund --registry <source> -- <package>@<version>` | `npm_config_cache=<temp>/registry-cache`, `npm_config_update_notifier=false`, `npm_config_audit=false`, `npm_config_fund=false` |
| PyPI | `uv tool install <package>==<version>` | `UV_DEFAULT_INDEX=<source>`, `UV_TOOL_DIR=<installPath>/tools`, `UV_TOOL_BIN_DIR=<installPath>/bin`, `UV_CACHE_DIR=<temp>/registry-cache`, `UV_PYTHON_DOWNLOADS=never`, `UV_NO_PROGRESS=1` |
| Go modules | `go install <package>@<version>` | `GOBIN=<installPath>/bin`, `GOPROXY=<source>`, `GOSUMDB=sum.golang.org`, `GOCACHE=<temp>/registry-cache/build`, `GOMODCACHE=<temp>/registry-cache/modules`, `GOTOOLCHAIN=local` |
| Cargo | `cargo install --root <installPath> --locked --version <version> <package>` | `CARGO_HOME=<temp>/registry-cache/cargo-home`, `CARGO_TARGET_DIR=<temp>/registry-cache/cargo-target`, `CARGO_INCREMENTAL=0`, `CARGO_REGISTRIES_CRATES_IO_INDEX=sparse+<source>`, `CARGO_TERM_COLOR=never`, `RUSTUP_HOME=<inherited or ~/.rustup>` |

Every `<temp>` above is the one temporary directory for that install. The PATH entry added to the plan is `node_modules/.bin` under the install path for npm and `bin` under it for the other ecosystems.

On Windows, npm is executed as `node.exe <npm-cli.js>` after DX locates the npm wrapper and checks that both files exist. This avoids depending on the shell wrapper.

### Integrity mechanisms

- npm: the exact version is pinned and the lockfile, audit, and funding features are disabled. Package and tarball integrity is handled by npm against the selected registry.
- PyPI: the exact `==` version is installed by uv from the selected index. Python downloads are disabled.
- Go modules: `GOSUMDB=sum.golang.org` verifies the module against the public checksum database, `GOTOOLCHAIN=local` prevents downloading a different toolchain, and `GOPROXY` points at the selected source.
- Cargo: `--locked` honors the package's committed lockfile when it has one, and the crates.io index is addressed with the sparse protocol at the selected source.

Registry dependencies and changes are not simulated. The plan shows the pinned candidate version and a note that the operation remains uncertain.

## Retry and integrity behavior

Direct downloads use bounded retries for transient network and server failures:

- Three attempts per source by default, clamped to 1 through 5.
- A 10 minute per-request timeout by default; `install` accepts `--download-timeout` from 1 second to 24 hours.
- Exponential backoff from 250 ms, capped at 30 seconds, with jitter. `Retry-After` is honored up to the same cap.
- Retryable: HTTP 408, 429, any 5xx, network errors, and an unexpected end of body. Not retryable: cancellation, deadline, and integrity errors.

A regional fallback is attempted only when the policy permits it and the catalog declares a mirror for that artifact. Custom and regional URLs must use HTTPS, reject unsafe redirects, and provide bytes matching the embedded SHA-256 pin. Integrity failures stop the install without falling back to another source.

Downloads set `Accept-Encoding: identity` and a `developers-club-dx` user agent. Redirects are limited to five and must stay on HTTPS without credentials, on the original host or a catalog-listed redirect host.

Payload size is limited to 1 GiB by default, raised to the artifact's `max_download_bytes` when larger, with a hard maximum of 8 GiB. Expanded archive content is limited separately.

## Examples

All examples use flags defined by `cmd/bootstrap/main.go`:

```powershell
# Read-only plan with the default automatic policy.
go run ./cmd/bootstrap plan --tools go

# Never use a mirror.
go run ./cmd/bootstrap plan --tools go --source-policy official-only

# Prefer official, then a verified mirror after retryable failures.
go run ./cmd/bootstrap plan --tools go --source-policy official-first

# Approve and execute the displayed plan without a TTY.
go run ./cmd/bootstrap install --tools go --source-policy mainland-china --yes

# Use a specific HTTPS source for one tool.
go run ./cmd/bootstrap plan --tools go --custom-source go=https://mirror.example/go1.27.3.windows-amd64.zip

# Use a local archive for one tool.
go run ./cmd/bootstrap plan --tools go --offline-archive go=C:\artifacts\go1.27.3.windows-amd64.zip

# Override the npm registry for a registry-backed tool.
go run ./cmd/bootstrap plan --tools typescript --registry npm=https://registry.example/npm/

# Prefer Homebrew when it is detected and declares an installer for the selected tools.
go run ./cmd/bootstrap plan --tools git,go --manager homebrew

# Tune concurrent archive downloads and per-source timeout.
go run ./cmd/bootstrap install --tools go --download-concurrency 2 --download-timeout 15m --yes

# Machine-readable plan.
go run ./cmd/bootstrap plan --tools go --json
```

`plan` requires `--tools`. `install` without `--yes` opens the interactive application; `--yes` requires `--tools` and approves the displayed plan in line mode.
