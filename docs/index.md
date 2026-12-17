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

<InstallTabs />

</div>

<StatStrip :items="[
  { value: '221', label: 'tool manifests' },
  { value: '18', label: 'developer profiles' },
  { value: '1,103', label: 'platform install paths' },
  { value: '14', label: 'package managers' },
  { value: '7', label: 'release targets' },
  { value: '0', label: 'servers or accounts' }
]" />

## Why DX exists

Setting up a development machine is a chain of small decisions with large consequences: which package manager, which version, which shell file, which PATH, which architecture, which mirror. Each step is documented somewhere different, and a wrong choice is often discovered much later.

DX does the whole chain once, visibly:

- It inspects the machine instead of assuming a clean slate.
- It shows the exact plan and waits for approval.
- It uses the package managers you already have instead of inventing another one.
- It verifies the result and tells the truth when something is only partially installed.
- It removes itself when it is done.

## How it works

<Pipeline />

## The plan is the product

Nothing is installed until you approve a plan. The same plan is available from the interface and from the command line:

```sh
dx-bootstrap plan --tools git,go
```

Each item discloses its source, version, package ID or digest, scope, destination, dependencies, setup actions, PATH changes, and the exact command that will run. Package-manager metadata can change between the preview and the transaction, so DX labels that uncertainty instead of pretending the preview is a guarantee. Existing tools are preserved, not silently upgraded.

## What is in the catalog

<ToolGroups />

The catalog currently holds 221 manifests across these and other ecosystems, plus 18 profiles that group tools for common workflows. See the [tool catalog](tool-catalog.md) for the full list and the [platform support page](platform-support.md) for which routes exist on each target.

## Real output, not a mockup

<TerminalWindow title="dx-bootstrap" subtitle="catalog">

```text
$ dx-bootstrap catalog

ID                 NAME                         CATEGORY                 VERSION CHANNEL
actionlint         actionlint                   quality.ci               stable
adb                Android Platform Tools       mobile.android           stable
android-build-tools Android SDK Build Tools 36.0.0 mobile.android       36.0.0
android-emulator   Android Emulator             mobile.android           stable
cmake              CMake                        cpp.build-system         stable
git                Git                          vcs                      stable
node               Node.js LTS                  javascript.runtime       lts
...
221 embedded tools  |  18 profiles
```

</TerminalWindow>

## Supported platforms

| Platform | Release architectures | Installer families |
| --- | --- | --- |
| Windows | amd64, arm64 | WinGet, Scoop, Chocolatey, Android SDK, Espressif EIM, pinned archives |
| macOS | amd64, arm64 | Homebrew, MacPorts, Android SDK, Espressif EIM, pinned archives |
| Linux | amd64, arm64 | APT, DNF, YUM, Pacman, Zypper, APK, existing Homebrew, pinned archives |
| FreeBSD | amd64 | FreeBSD `pkg`, pinned archives |

Tool availability varies by platform and is reported honestly rather than claimed. The [platform support page](platform-support.md) has the full matrix.

## Security posture

- Downloads use HTTPS with certificate validation. There is no HTTP fallback.
- Direct archives are pinned to catalog SHA-256 digests. A checksum fetched from the same source is not treated as proof.
- Release metadata is signed with Ed25519, and the launcher verifies the SHA-256 of the binary it downloads before running it.
- Registry installs use exact versions and temporary caches.
- No telemetry, analytics, tracking pixels, or account system exists.
- Logs stay local, and diagnostic reports are redacted and created only on request.

Read the [security model](security.md) for what is verified, what is not, and where the trust boundary actually sits.

## What DX is not

DX is an installer, not a package manager or a platform. It does not replace WinGet, Homebrew, APT, DNF, Pacman, Zypper, APK, or FreeBSD `pkg`; it coordinates them. It does not create a persistent DX command, run a background service, register an account, or collect telemetry.

## Start here

- [Quick start](quick-start.md) - build, preview a plan, install interactively or non-interactively.
- [Terminal interface](tui-design.md) - screens, keyboard and mouse controls, and accessibility behavior.
- [Source selection](source-selection.md) - official sources, regional mirrors, registries, and offline archives.
- [Regional support](regional-support.md) - how region signals are used and what they never do.
- [Offline installation](offline-installation.md) - signed bundles and local archives.
- [Architecture](architecture.md) - how detection, planning, installation, and verification fit together.
- [Troubleshooting](troubleshooting.md) - common failures and what they mean.
- [Release process](release-process.md) - signing, publishing, and rollback.
- [Adding tools](adding-tools.md) and [manifest authoring](manifest-authoring.md) - extend the catalog correctly.

<div class="dx-rule"></div>

<div class="dx-section">

<span class="dx-kicker">Distribution</span>

DX is distributed from GitHub Pages as a static site. There is no backend, database, account system, or paid hosting, and no DX executable stays installed after a run. Releases are signed, and every launcher verifies the SHA-256 of the binary it downloads before running it.

</div>
