# Troubleshooting

DX reports errors in three places:

- Command-line runs print `dx-bootstrap: <error>` to stderr and exit with status 1.
- The terminal workspace shows the message in its status line and, for installation failures, in Activity or Results.
- The line-oriented fallback prints the plan and the error in plain text.

Most messages name the exact tool, source, or path involved. Read that part first; it usually identifies which layer failed: argument parsing, detection, planning, download, installation, or verification.

## The installer will not start

Without `--yes`, DX refuses to start an interactive install when stdin or stdout is not a terminal:

```text
interactive approval requires a terminal; catalog, inventory, and plan commands are available without one
```

Open a real terminal, or use `catalog`, `inventory`, or `plan` for inspection. `install --tools ... --yes` is the non-interactive path.

If the full-screen interface fails to render, DX prints:

```text
Interactive renderer unavailable: <error>
Continuing in line-oriented terminal mode.
```

The line mode still asks for tools, shows the plan, and requires you to type `yes`. If you want the workspace instead, try a terminal that reports a size and supports cursor addressing, such as Windows Terminal, a modern macOS terminal, or a Linux terminal emulator.

## A flag or value is rejected

| Message | Meaning | Fix |
| --- | --- | --- |
| `plan requires --tools with one or more catalog IDs` | `plan` was called without a selection. | Pass `--tools git,go`. |
| `--yes requires --tools with one or more catalog IDs` | Non-interactive approval needs a selection. | Add `--tools`. |
| `unknown tool "<id>"` | The ID is not in the embedded catalog. | Check the spelling with `catalog`. |
| `package manager "<name>" is not detected on this machine` | `--manager` named something absent. | Run `inventory`, or omit `--manager`. |
| `unsupported source policy "<value>"` | The policy is not one of the five accepted values. | Use `automatic`, `official-only`, `official-first`, `mainland-china`, or `global`. |
| `download concurrency must be between 1 and 8` | `--download-concurrency` is out of range. | Use 1–8; the default is 3. |
| `download timeout must be between 1s and 24h0m0s` | `--download-timeout` is out of range. | Use `1s`–`24h`; the default is `10m`. |
| `custom source must use tool-id=value` | A `--custom-source` value lacks `=` or a part. | Write `--custom-source go=https://...`. |
| `custom source for "<id>" was supplied more than once` | Duplicate assignment. | Keep one entry per tool. |
| `offline archive must use tool-id=value` | Same rule for `--offline-archive`. | Write `--offline-archive go=C:\path\archive.zip`. |
| `registry must use ecosystem=https://registry.example` | Malformed `--registry`. | Write `--registry npm=https://registry.example/`. |
| `unsupported registry ecosystem "<name>"` | Unknown registry. | Use `npm`, `pypi`, `go-modules`, or `cargo`. |
| `registry URL must use HTTPS and contain no credentials, query, or fragment` | The registry URL is unsafe or ambiguous. | Use a plain HTTPS base URL. |

`--tools` accepts commas, spaces, tabs, and newlines; IDs are deduplicated and sorted.

## No tools or package managers are detected

Run:

```powershell
go run ./cmd/bootstrap inventory
```

DX inventories command names on the process `PATH`, a bounded set of standard tool locations, and supported package databases. It does not scan arbitrary disks or query every manager's package database. If a tool is missing:

- Open a new terminal after installing it. On Windows the process `PATH` is refreshed from the user and machine registry values, but a different running process can still hold an old copy.
- Confirm the executable is in a directory DX searches. A tool installed only in a nonstandard folder may not appear; add that folder to `PATH`.
- Package records without a visible executable are reported as `unknown` and preserved, not reinstalled.
- WinGet export can fail when a configured source is unavailable or requires an agreement. DX does not accept source agreements automatically.

Distribution detection on Linux reads `/etc/os-release`; without it the platform is labeled `unknown Linux distribution`. FreeBSD is the only BSD variant supported for installation.

## A tool is unsupported or the plan is blocked

`plan` prints the plan and then exits with:

```text
plan contains blocking issues; no commands were run
```

Blocking issue messages include:

- `the current operating system and architecture are not supported by this tool`
- `an existing <state> installation needs manual review; DX will not replace it`
- `no supported installer is available through detected package managers and no verified archive exists`
- `custom and offline sources require a platform-specific artifact pinned in the catalog`
- `the selected registry ecosystem is not configured for this tool`
- `could not safely plan PATH updates: <reason>`
- `selected tool "<a>" conflicts with selected tool "<b>"`
- `existing tool "<a>" conflicts with this selection and will be preserved`

DX will not bootstrap a package manager, add a repository, substitute an undeclared package, or replace a broken or unknown installation. Check the manifest's declared platforms, install a supported package manager, or select a tool that has a route for this machine. `plan --json` still writes the plan before exiting with status 1.

Native alternatives: when a tool is unavailable here but its manifest declares one, the Tools screen offers the alternative. Review its stated compatibility limits in the details panel before accepting it.

## Conflicting or broken installations

States such as `broken`, `partial`, and `conflicting` are preserved and block the plan. DX never overwrites them automatically. The usual causes are a half-finished manual install, two package managers owning the same executable, or a binary built for another CPU architecture.

Architecture mismatches appear in inventory as:

```text
binary architecture <found> does not match host architecture <host>
```

Repair or remove the existing installation yourself, then refresh inventory with `r` in the workspace or rerun `inventory`. If a package record remains without an executable, DX keeps showing it as `unknown` until the manager's record is removed.

## Regional signals conflict

With the default `automatic` policy, DX may refuse to choose a download region when locale, time zone, or operating-system signals disagree:

```text
regional signals conflict; select Mainland China or Global manually
```

Choose a policy explicitly: `--source-policy mainland-china` or `--source-policy global`, or the corresponding Sources buttons. `official-first` and `mainland-china` both try the official URL first and allow an eligible verified mirror after retryable failures. `official-only` and `global` never use regional mirrors. See [regional behavior](regional-support.md).

## Downloads fail

### Checksum or signature mismatch

The base error is:

```text
downloaded artifact failed integrity verification
```

It is followed by a specific reason, such as:

- `SHA-256 mismatch from <source>`
- `source <name> returned <n> bytes; expected <m>`
- `Ed25519 signature mismatch from <source>`
- `offline archive SHA-256 mismatch`

A mismatch means the bytes on disk are not the catalog-pinned bytes. DX does not fall back to another source after an integrity failure, and it does not disable the check. Do not bypass it. Re-download from the official source, check for a proxy or antivirus that rewrites content, and verify that an offline archive is the exact catalog version for this operating system and architecture.

### Timeout

A per-executable version check that exceeds its deadline reports:

```text
version check timed out after 10 seconds
```

Archive downloads have their own per-source timeout. Raise it with `--download-timeout` (up to `24h`), lower `--download-concurrency` to reduce contention, or retry on a better connection. Transient network and server failures are retried up to three attempts per source with bounded backoff; a timeout that repeats across sources usually means the network, not DX.

Inventory refreshes in the workspace and in the line fallback have a five-minute limit. The line fallback retries once after printing:

```text
Inventory refresh timed out; retrying once.
```

If it still fails: `could not refresh inventory before execution: <error>`.

### HTTP or redirect failure

Messages such as `download from <source> returned HTTP <code>: <code>`, `download redirected to an unapproved origin`, or `download exceeded the redirect limit` come from the source server or its redirects. Retry the official URL, and check whether a proxy or mirror is rewriting redirects.

## A direct archive or offline source is rejected

Custom URLs must use HTTPS and must still serve bytes matching the embedded catalog SHA-256. Local archives must be absolute paths to existing regular non-symlink files that match the same pin. Message examples:

- `offline archive must be an existing regular, non-symlink file: <path>`
- `choose either a custom HTTPS source or an offline archive, not both`
- `custom source is invalid: <reason>`
- `tool "<id>" has both a custom source and an offline bundle archive`
- `tool "<id>" has multiple offline archives configured`
- `SHA-256 digest does not match the signed metadata`

Signed bundles must match the current platform and architecture, be signed by the key pinned into the client, and contain only the signed files listed in their manifest. DX rejects unsigned or modified substitutes. See [offline installation](offline-installation.md).

Note that the UI can only set a custom source or local archive for a tool that has a catalog-pinned artifact for this platform:

```text
<tool> has no catalog-pinned archive for this platform
```

## A package-manager prompt appears

This is expected. The manager runs in the terminal only after you explicitly approve the plan. DX does not accept package agreements for you. Read the prompt and answer it directly.

To stop, use the manager's normal cancellation key or Ctrl+C. DX then rescans and records the actual tool state, which may be `partly installed` rather than `failed` if the manager changed the machine before stopping.

## The PATH update failed after installation

The tool may be installed while the persistent PATH change failed. Results then show `partly installed; needs attention` with a diagnostic such as:

```text
tool passed verification, but its persistent PATH update failed: <reason>
PATH requires a manual update: <command>
```

The line fallback prints `PATH update needs attention: <error>`.

DX persists PATH entries differently per platform:

- Windows: the current-user `Path` value in the environment registry. Other already-running processes will not see it until restarted.
- macOS and Linux: the startup file for the detected shell (`~/.zshrc`, `~/.bashrc`, `~/.bash_profile` for macOS bash, `~/.profile` for sh/dash/ash, or a fish `conf.d` file). An unknown shell produces a manual command instead.
- When the startup file cannot be safely inspected or is not a regular file, DX does not edit it and gives you the command to run yourself.

Run the manual command shown, open a new shell, and refresh inventory.

## The interface shows garbled characters

Force ASCII:

```powershell
$env:DX_ASCII = "1"
go run ./cmd/bootstrap
```

Or force Unicode on a capable terminal with `DX_ASCII=0`. On Windows, a console code page other than 65001 (UTF-8) triggers ASCII automatically when Windows Terminal, `TERM`, and ConEmu markers are absent. Setting `TERM=dumb` also selects ASCII.

Colors follow the terminal's reported background; DX has no separate high-contrast mode. If contrast is poor, adjust your terminal theme. All controls remain keyboard-reachable when a terminal does not send mouse events.

## Temporary cleanup reports an error

On exit DX prints `Temporary bootstrap workspace removed.` when cleanup succeeds. Otherwise it prints:

```text
temporary cleanup failed: <error>
```

Archive or registry cleanup notices can also appear in Results, for example `Temporary archive cleanup for <tool> needs attention: <error>`.

Remove only the exact path named by the message after verifying it is a DX temporary directory. Do not remove shared package-manager caches.

## Release verification or generation fails

For `verify-release`:

- `read checksum list: ...` or `read checksum signature: ...` means `SHA256SUMS` or `SHA256SUMS.sig` is missing from the directory.
- `published public key does not match the key pinned in this executable` means `SHA256SUMS.pub` belongs to a different release key. Use the matching build or release.
- An artifact checksum failure means the release directory is incomplete or modified; re-download it.

For release generation:

- Confirm the version is `vMAJOR.MINOR.PATCH` with an optional prerelease suffix.
- Use an HTTPS origin with no credentials, port, query, or fragment. An optional path prefix such as `/dx-installer` is allowed for project sites, but it must not end with a slash or contain empty or `..` segments.
- Confirm the signing key is Ed25519 and the Unix key file is owner-only.
- Confirm each prebuilt artifact is a regular executable of the requested target architecture.
- Choose a new version if that version directory already exists.
- For deployment, confirm remote OpenSSL supports Ed25519, `sha256sum` and GNU `mv -T` exist, the remote `releases` directory is pre-created, and SSH known-host verification succeeds.

## Getting help

From Results, press `d` and choose a new file path to write a redacted JSON diagnostic report. It contains the platform, selected tools, inventory warnings, and the session report, with credentials and user-directory paths redacted and command lines and executable paths omitted. Attach it to a bug report at <https://github.com/biszdevelopers/dx-installer/issues>. It is only created when you ask for it and never overwrites an existing file.
