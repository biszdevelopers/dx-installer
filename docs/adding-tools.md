# Adding a tool

This page is the end-to-end workflow for adding a tool to the embedded catalog. The manifest field reference lives in [Manifest authoring](manifest-authoring.md); platform and live-coverage limits are in [Platform support](platform-support.md).

## Where the pieces live

| Path | Purpose |
| --- | --- |
| `internal/catalog/data/tools/<id>.yaml` | Tool manifests, one file per tool by convention. |
| `internal/catalog/data/profiles/<id>.yaml` | Editable profiles that select tools. |
| `internal/catalog/schema/tool.schema.json` | JSON Schema for editors and documentation. |
| `internal/catalog/schema/profile.schema.json` | Profile schema. |
| `internal/domain/tool/manifest.go` | Go types and runtime validation. |
| `internal/catalog/catalog.go` | Embedded loading, strict YAML decoding, and graph validation. |
| `cmd/catalog-check/main.go` | Catalog checker used to validate the embedded catalog. |
| `cmd/bootstrap/main.go` | CLI entry point: `catalog`, `inventory`, `plan`, `install`, `verify-release`. |

## 1. Verify the tool facts

Before writing YAML, confirm from an authoritative source:

- The executable name and a harmless version argument on every claimed platform. Avoid arguments that execute code, open a shell, or mutate state; `-c`, `--command`, `--eval`, `-e`, `/c`, `-Command`, and `-EncodedCommand` are rejected by validation.
- The exact package ID and source label against maintained package-manager metadata, for each manager you intend to declare.
- For a direct archive: the publisher URL, exact version, archive format, SHA-256, archive root, and whether the publisher serves a checksum list.
- Which OS and architecture combinations the upstream project and the package actually support.

Do not invent hashes, copy a hash from a different version, or rely on an unverified mirror. A regional URL must serve the same pinned payload as the official URL.

## 2. Choose the install route

Each declared OS/architecture pair needs a route. A manifest may mix route types, and different platforms may use different ones.

| Route | Use when | Key requirements |
| --- | --- | --- |
| Package manager (`installers`) | The manager exists on the target and the package is verified. | Manager/platform/scope combination valid; exact package ID; source label. |
| Registry (`registry_installers`) | The tool is published to npm, PyPI, Go modules, or Cargo at an exact version. | User scope; HTTPS registry URL; runtime tool declared as a dependency for that platform. |
| Direct archive (`artifacts`) | No reliable package exists, or the publisher archive is the supported route. | Pinned SHA-256; safe archive root; declared format; limits as needed. |
| `provided_by` | Another catalog tool ships this executable. | Provider is a declared dependency and has no competing installer on this tool. |

At plan time, for a missing tool, DX tries custom/offline sources first, then a requested registry override, then package-manager installers in detected order, then a catalog artifact, then the first registry installer. See [Architecture](architecture.md) for the exact order and the preservation rules.

Choose only routes you can verify. A manager entry in the catalog says nothing about whether the package manager is installed on a user's machine; the plan reports that at runtime.

## 3. Write the manifest

Create `internal/catalog/data/tools/<id>.yaml`. The file name is a convention; the `id` field is the catalog identity. A minimal shape:

```yaml
schema_version: 1
id: example-formatter
name: Example Formatter
category: formatting.example
description: Formats example source files from the command line.
version:
  channel: stable
  upgrade_policy: never_automatically
executables: [example-fmt]
version_args: [--version]
dependencies: []
conflicts: []
platforms:
  linux: [amd64]
installers:
  - platform: linux
    manager: apt
    package_id: example-formatter
    scope: system
    source: configured-apt-repositories
```

While writing:

- Keep `upgrade_policy` at `never_automatically`; it is not optional.
- Declare only tested operating systems and architectures in `platforms`.
- Use `dependencies` for prerequisites shared by every OS and `platform_dependencies` for OS-specific ones.
- Add `conflicts` only for tools that genuinely cannot coexist.
- Use `platform_alternatives` when a native replacement exists for an unsupported OS/architecture, and write a factual one-line reason.
- Never put shell fragments, scripts, or arbitrary commands in YAML. Vendor setup must use a typed action such as `zephyr-sdk-setup`.
- For direct archives, declare `archive_root`, any size limits, redirect hosts, version marker, PATH entries, and the installation note. Test traversal, unsafe links, malformed files, and configured limits.

## 4. Update profiles

Profiles are validated at load: every tool ID must exist and must not repeat. Add the new tool to `complete` (the full-catalog profile) and to any developer profile where it belongs, for example `internal/catalog/data/profiles/go.yaml`. Applying a profile only changes the selection; it does not install anything.

## 5. Add focused tests

Add or refine tests in the package that owns the behavior you changed:

| Behavior | Package |
| --- | --- |
| Field validation and cross-field rules | `internal/domain/tool` |
| Graph checks, duplicates, cycles, strict decoding | `internal/catalog` |
| Dependency order, preservation, source choice, blockers | `internal/planning` |
| Executable discovery, version bounds, health patterns | `internal/detection` |
| Manager command construction and inventory | `internal/adapters/packagemanager` |
| Registry command construction | `internal/adapters/registry` |
| Archive extraction and installation layout | `internal/artifacts` |
| PATH planning and persistence targets | `internal/pathconfig` |

New behavior, not just new data, needs a test. For a pure manifest addition, a graph/validation test that loads the catalog is usually enough.

## 6. Validate locally

Run these from the repository root:

```powershell
go run ./cmd/catalog-check
go run ./cmd/catalog-check -matrix
go test ./...
go vet ./...
```

`catalog-check` loads the embedded catalog with the same code path as the application. On success it prints tool, profile, and platform/architecture install path counts. `-matrix` additionally reports, for Windows, macOS, and Linux on amd64 and arm64, the number of direct routes, native alternatives, and unavailable tools, listing the missing IDs.

Inspect the catalog and the plan:

```powershell
go run ./cmd/bootstrap catalog
go run ./cmd/bootstrap catalog --json
go run ./cmd/bootstrap inventory --json
go run ./cmd/bootstrap plan --tools example-formatter
```

`plan` accepts these flags:

| Flag | Meaning |
| --- | --- |
| `--tools id1,id2` | Required; selected catalog IDs. |
| `--manager <name>` | Prefer a package manager that is already detected on this machine. |
| `--source-policy <policy>` | `automatic`, `official-only`, `official-first`, `mainland-china`, or `global`. |
| `--custom-source tool-id=https://...` | Catalog-pinned custom HTTPS source; repeatable. |
| `--offline-archive tool-id=<absolute path>` | Catalog-pinned local archive; repeatable. |
| `--registry ecosystem=https://...` | Registry override; repeatable. |
| `--offline-bundle <directory>` | Signed platform-specific offline bundle. |
| `--json` | Machine-readable plan. |

A blocked plan is reported as an error and no commands run. Review the printed source, command, SHA-256, install path, scope, and PATH changes.

## 7. Exercise the installer

On a disposable machine, VM, or container:

```powershell
go run ./cmd/bootstrap install --tools example-formatter --yes
```

`--yes` approves the preselected plan in line mode. Without a terminal, interactive approval is refused; with `--yes`, the plan is displayed and approved from the injected confirmation. Optional flags `--download-concurrency` (1-8, default 3) and `--download-timeout` (1 second to 24 hours, default 10 minutes) control archive downloads.

Check:

- The tool is found after installation and its version command reports a healthy version.
- The versioned install directory is correct for the platform and was not overwritten.
- Any persistent PATH change is the one shown in the plan, and the current process sees the directory during verification.
- A second run preserves the existing installation instead of reinstalling it.
- Uninstalling or removing the tool and rerunning produces the expected missing/preserve behavior.

For package-manager routes, exercise the exact manager and package on the platform you claim. For a direct archive, also try a corrupted archive and a wrong digest to confirm rejection.

## 8. Commit

Use the repository scripts, committing each changed file separately with a specific Conventional Commit:

```powershell
./scripts/commit-one.ps1
./scripts/commit-series.ps1
```

Keep the manifest, profile update, and tests in reviewable commits. Do not commit generated release output.

## Review checklist

- [ ] Every claimed OS/architecture pair has a verified route.
- [ ] Package IDs, source labels, URLs, versions, and hashes come from maintained sources.
- [ ] Scope is valid for each manager and matches the package's actual install behavior.
- [ ] Dependencies support every declared architecture, and registry runtimes are declared.
- [ ] Conflicts and platform alternatives are factual and one-directional where appropriate.
- [ ] `catalog-check`, `go test ./...`, and `go vet ./...` pass.
- [ ] `plan --tools <id>` shows the expected source, command, digest, path, and PATH disclosure.
- [ ] Live install coverage is recorded accurately.

An embedded manifest does not prove that a manager installs the intended publisher package or that an artifact works on every declared platform. Record live install coverage accurately and keep unsupported manager/tool pairs out of claims about tested support.
