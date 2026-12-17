---
layout: home

hero:
  name: DX
  text: A developer environment that actually works.
  tagline: One command on Windows, macOS, Linux, or FreeBSD. Choose the tools you need, review the plan, and DX installs, configures, verifies, and cleans up after itself.
  image:
    src: /logo.svg
    alt: DX
  actions:
    - theme: brand
      text: Get started
      link: /quick-start
    - theme: alt
      text: View on GitHub
      link: https://github.com/biszdevelopers/dx-installer

features:
  - title: One command, every platform
    details: Windows PowerShell, macOS, Linux, and FreeBSD on x64 and ARM64, with a terminal interface that works when the installer is piped straight from the internet.
  - title: You approve the plan
    details: DX previews each install, preserves working tools, blocks conflicts, and never runs a package-manager transaction without your review.
  - title: Verified, not assumed
    details: Installs are followed by version and architecture checks, and direct archives must match catalog SHA-256 digests.
  - title: Region aware
    details: Automatic, official-only, or verified regional mirrors, chosen from local signals without geolocating your network.
  - title: Nothing left behind
    details: DX runs from a temporary location, restores the terminal, and removes its own files. It installs tools, not itself.
  - title: Free to distribute
    details: Static hosting on GitHub Pages, signed releases, and no server, database, or paid infrastructure.
---

<div class="dx-section">

<span class="dx-kicker">Example session</span>

<TerminalWindow title="dx" subtitle="example session">

```text
$ curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh

DX  developer workspace                          linux  /  amd64

  Detected   apt  ·  git  ·  node  ·  python3
  Selected   git  node  pnpm  jdk  go
  Plan       4 to install  ·  1 already present  ·  0 blocked

  Every install is previewed and approved before it runs.
```

</TerminalWindow>

</div>

## Install

The same signed release serves every launcher. No runtime, package manager, or account is needed before DX starts; it uses the package managers already on your system for the tools you choose.

::: code-group

```powershell [Windows]
irm https://biszdevelopers.github.io/dx-installer/install.ps1 | iex
```

```sh [macOS, Linux, FreeBSD]
curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh
```

:::

Preview without installing, or select tools directly:

```sh
curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh -s -- plan --tools git,go
curl -fsSL https://biszdevelopers.github.io/dx-installer/install.sh | sh -s -- install --tools git,go --yes
```

## What DX does

<div class="dx-grid">
  <div class="dx-card"><h3>Detects what is already there</h3><p>Scans executables, versions, architectures, and package ownership so a working tool is preserved instead of reinstalled.</p></div>
  <div class="dx-card"><h3>Resolves dependencies</h3><p>Installs prerequisites first, removes duplicates, and skips only the dependents of a failed install.</p></div>
  <div class="dx-card"><h3>Shows the plan first</h3><p>Every source, command, scope, digest, destination, and PATH change is listed before anything runs.</p></div>
  <div class="dx-card"><h3>Verifies the result</h3><p>A package manager exiting zero is not proof. DX checks the installed tool and reports partial or failed installs honestly.</p></div>
  <div class="dx-card"><h3>Configures the environment</h3><p>PATH and tool-specific variables are added once, at user scope where possible, without overwriting your existing configuration.</p></div>
  <div class="dx-card"><h3>Cleans up</h3><p>Temporary files, downloaded archives, and the DX executable itself are removed when the run ends.</p></div>
</div>

## What DX is not

DX is an installer, not a package manager or a platform. It does not replace WinGet, Homebrew, APT, DNF, Pacman, Zypper, APK, or FreeBSD `pkg`; it coordinates them. It does not create a persistent DX command, run a background service, register an account, or collect telemetry.

## Supported platforms

| Platform | Release architectures | Installer families |
| --- | --- | --- |
| Windows | amd64, arm64 | WinGet, Scoop, Chocolatey, Android SDK, Espressif EIM, pinned archives |
| macOS | amd64, arm64 | Homebrew, MacPorts, Android SDK, Espressif EIM, pinned archives |
| Linux | amd64, arm64 | APT, DNF, YUM, Pacman, Zypper, APK, existing Homebrew, pinned archives |
| FreeBSD | amd64 | FreeBSD `pkg`, pinned archives |

Tool availability varies by platform and is reported honestly rather than claimed. The [platform support page](platform-support.md) has the full matrix, and the [tool catalog](tool-catalog.md) lists every tool.

## Where to go next

- [Quick start](quick-start.md) - build, preview a plan, install interactively or non-interactively.
- [Terminal interface](tui-design.md) - screens, keyboard and mouse controls, and accessibility behavior.
- [Source selection](source-selection.md) - official sources, regional mirrors, registries, and offline archives.
- [Security model](security.md) - what is verified, what is not, and where the trust boundary is.
- [Architecture](architecture.md) - how detection, planning, installation, and verification fit together.
- [Troubleshooting](troubleshooting.md) - common failures and what they mean.

<div class="dx-rule"></div>

<div class="dx-section">

<span class="dx-kicker">Distribution</span>

DX is distributed from GitHub Pages as a static site. There is no backend, database, account system, or paid hosting, and no DX executable stays installed after a run. Releases are signed, and every launcher verifies the SHA-256 of the binary it downloads before running it.

</div>
