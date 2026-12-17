# Quick start

DX is a single Go executable with three kinds of commands:

- Read-only inspection: `catalog`, `inventory`, and `plan`.
- Installation: `install` (also named `tui`), which opens the terminal workspace or runs a line-oriented flow.
- Release verification: `verify-release`.

Nothing is installed until you approve a reviewed plan.

## Run from a published release

The hosted launchers download the DX executable for your platform into a temporary folder, verify its SHA-256 digest, start it, and remove it when DX exits. They do not install Go or a package manager; any package manager DX uses must already be present.

### Windows PowerShell

```powershell
irm https://biszdevelopers.github.io/dx-installer/install.ps1 | iex
```

To run a read-only command instead of opening the interface, fetch the launcher as a script block and pass arguments:

```powershell
$dx = [scriptblock]::Create((irm 'https://biszdevelopers.github.io/dx-installer/install.ps1'))
& $dx catalog
& $dx inventory
& $dx plan --tools 'git,github-cli'
```

### macOS, Linux, and FreeBSD

```sh
curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh
```

Pass a command after `--`:

```sh
curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh -s -- catalog
curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh -s -- inventory
curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh -s -- plan --tools git,github-cli
```

The launchers need an attached terminal for the interactive installer. Read-only commands work without one.

## Build from source

Install Go 1.26 or later, clone the repository, and run from the repository root:

```powershell
go run ./cmd/bootstrap
go run ./cmd/bootstrap catalog
go run ./cmd/bootstrap inventory
go run ./cmd/bootstrap plan --tools git,github-cli
```

Build a single executable for the current machine:

```powershell
go build -trimpath -o dx-bootstrap.exe ./cmd/bootstrap
```

On macOS, Linux, or FreeBSD use `-o dx-bootstrap` instead. The examples below use `go run ./cmd/bootstrap`; replace it with `.\dx-bootstrap.exe` or `./dx-bootstrap` if you built the binary.

Running `go run ./cmd/bootstrap` with no arguments opens the interactive workspace.

## Command reference

| Command | Purpose | Needs a terminal |
| --- | --- | --- |
| `dx-bootstrap` | Open the interactive workspace. | Yes |
| `catalog [--json]` | List the embedded tool manifests. | No |
| `inventory [--json]` | Inspect the current machine. | No |
| `plan --tools ...` | Build and preview an installation plan. | No |
| `install [flags]` | Install after approval, or open the workspace. | Yes unless `--yes` |
| `verify-release --directory PATH` | Verify a signed release directory with the key pinned in this build. | No |
| `help`, `--help`, `-h` | Print usage. | No |

An unknown command prints `unknown command "<name>"; use --help for usage` and exits with status 1.

## Inspect the catalog

```powershell
go run ./cmd/bootstrap catalog
go run ./cmd/bootstrap catalog --json
```

The table lists each tool's ID, name, category, and version channel, followed by a summary of embedded tools and profiles. `--json` writes the full manifest list instead.

## Inspect the environment

```powershell
go run ./cmd/bootstrap inventory
go run ./cmd/bootstrap inventory --json
```

The plain output starts with the detected operating system, architecture, and distribution when one is known, then the detected package managers. For each catalog tool it shows the ID, name, and state, then each detected executable's version and path, its architecture check, and any diagnostic. Package-database records are listed as `package:` lines. Inventory warnings are printed last.

Detection looks at:

- Executables on the process `PATH`, refreshed first so a just-finished install is visible.
- A bounded set of known tool directories, including package-manager shims, SDK folders, version-manager layouts, and language runtime folders. At most 512 discovered install directories are scanned.
- Supported package databases for the detected managers.

Each executable version check has a 10-second timeout. A full scan queries every detected package manager and can take minutes on a busy machine. If an executable cannot be found but a package record exists, the tool is shown as `unknown` and preserved rather than reinstalled.

Common states are `missing`, `healthy`, `outdated`, `broken`, `partial`, `conflicting`, `unsupported`, and `unknown`.

## Preview a plan

```powershell
go run ./cmd/bootstrap plan --tools git,github-cli
```

`--tools` accepts catalog IDs separated by commas, spaces, tabs, or newlines. IDs are deduplicated and sorted. `plan` requires at least one ID:

```text
plan requires --tools with one or more catalog IDs
```

Planning is read-only. For each selected tool and its dependencies the plan lists the action, manager, package identifier or artifact kind, configured source, scope, command, candidate version, package operations, and any blocking issue. Existing healthy or outdated tools are preserved, not upgraded.

### `plan` flags

| Flag | Meaning |
| --- | --- |
| `--tools ids` | Required. Comma-separated catalog tool IDs. |
| `--manager name` | Prefer a detected package manager, for example `apt` or `homebrew`. |
| `--source-policy policy` | `automatic` (default), `official-only`, `official-first`, `mainland-china`, or `global`. |
| `--custom-source tool-id=https://URL` | Catalog-pinned custom HTTPS archive source. Repeatable. |
| `--offline-archive tool-id=absolute-path` | Catalog-pinned local archive. Repeatable. |
| `--registry ecosystem=https://URL` | Registry override for `npm`, `pypi`, `go-modules`, or `cargo`. Repeatable. |
| `--offline-bundle absolute-directory` | Signed platform-specific offline bundle. |
| `--json` | Write the plan as JSON. |

`--manager` must name a manager detected on this machine, or the command fails with `package manager "<name>" is not detected on this machine`.

An invalid policy fails with `unsupported source policy "<value>"`.

### What the plan preview shows

APT, DNF, YUM, Pacman, Zypper, APK, and FreeBSD `pkg` use non-installing dry runs against existing repository metadata. Chocolatey uses its no-op mode, Homebrew uses `--dry-run` with automatic updates disabled, and Scoop and MacPorts show candidate metadata and dependency lists while disclosing that those lists are not full transaction simulations. WinGet and Android SDK tools inspect available-version metadata; Espressif EIM shows the catalog-pinned release. Managers that cannot show a complete transaction say so in the plan.

DX does not refresh repositories while planning and does not accept package-source or SDK license agreements. WinGet, Chocolatey, Homebrew, and Android SDK queries may contact their configured sources to inspect current metadata. A cached preview can be stale by the time you install.

If the plan contains a blocking issue, `plan` prints it and exits with status 1:

```text
plan contains blocking issues; no commands were run
```

Blocking examples include an unsupported platform, an existing broken or conflicting installation, a missing dependency provider, or no available installer or verified archive.

## Install

### Interactive

Run `go run ./cmd/bootstrap` (or `install` with no `--yes`) in an attached terminal. The workspace opens on Home. Select tools in Tools or start from a profile, then open Plan. The final approval refreshes inventory first; if the plan changed or became blocked, DX returns to review and asks for approval again.

Package-manager prompts remain visible. Press `q` or Ctrl+C to exit. See the [terminal interface guide](tui-design.md) for screens and controls.

### Non-interactive

```powershell
go run ./cmd/bootstrap install --tools git,go --yes
```

`--yes` requires `--tools`:

```text
--yes requires --tools with one or more catalog IDs
```

With `--yes`, DX runs the line-oriented flow with the first approval supplied. It prints the reviewed plan, executes it, and prints a result summary. If inventory changes the plan after the refresh, it prints the new plan and asks again; it never approves a changed plan automatically. If no further input is available, the run stops without running the changed plan.

`install` accepts the same source flags as `plan`, plus:

| Flag | Meaning |
| --- | --- |
| `--tools ids` | Preselect tool IDs; required with `--yes`. |
| `--yes` | Approve the first displayed plan in line mode. |
| `--download-concurrency n` | Concurrent archive downloads, 1 to 8. Default 3. |
| `--download-timeout duration` | Per-source archive download timeout, `1s` to `24h`. Default `10m`. |

Out-of-range values fail before anything runs:

```text
download concurrency must be between 1 and 8
download timeout must be between 1s and 24h0m0s
```

### Three execution modes

| Mode | How it starts | Behavior |
| --- | --- | --- |
| Interactive workspace | Attached terminal, no `--yes`. | Full-screen Bubble Tea interface with mouse and keyboard, then approval. |
| Line fallback | Bubble Tea cannot render, or `--yes` is used. | Plain text prompts: choose IDs if none are preselected, review the plan, type `yes` to approve. |
| Non-interactive | `--yes` with `--tools`, no terminal. | The same line flow with the first approval pre-filled. Requires renewed approval only if the plan changes. |

Without `--yes`, a non-terminal invocation exits before changes:

```text
interactive approval requires a terminal; catalog, inventory, and plan commands are available without one
```

## Source options

The Sources screen and the `--source-policy` flag choose how official and regional sources are used. `--custom-source`, `--offline-archive`, `--registry`, and `--offline-bundle` apply only to tools with a matching artifact or registry installer.

```powershell
go run ./cmd/bootstrap plan --tools go --source-policy official-only
go run ./cmd/bootstrap plan --tools typescript --registry npm=https://registry.example/npm/
go run ./cmd/bootstrap install --tools go --offline-archive go=C:\artifacts\go1.27.3.windows-amd64.zip --yes
```

Direct archives and local sources remain bound to the SHA-256 digest in the embedded catalog. A custom URL must use HTTPS and serve bytes matching that digest. Local archives must be absolute paths to existing regular non-symlink files. A signed bundle must match the current platform and architecture and be signed by the key pinned into the client.

See [source behavior](source-selection.md), [regional behavior](regional-support.md), and [offline installation](offline-installation.md) for the full rules.

## Verify a release

```powershell
go run ./cmd/bootstrap verify-release --directory .\dist
```

This checks `SHA256SUMS`, `SHA256SUMS.sig`, and `SHA256SUMS.pub` against the public key pinned in this executable, then verifies every listed artifact.

## Tests and checks

```powershell
gofmt -w <changed-Go-files>
go test ./...
go vet ./...
go run ./cmd/catalog-check
```

These do not invoke package managers to install software. The `Package manager integration` GitHub Actions workflow provisions disposable Linux containers and a FreeBSD VM for live install checks; run live installs only in a separate disposable environment.
