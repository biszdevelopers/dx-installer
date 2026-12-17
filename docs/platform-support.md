# Platform support

DX ships one bootstrap binary per release target and maps the machine it runs on to a catalog platform. Detection lives in `internal/platform/detect.go`; package-manager detection, scopes, and command construction live in `internal/adapters/packagemanager`. A manifest route says where an install is allowed to run. It is not proof that the package manager, the network, or the upstream package has been exercised on that machine.

## Release and install targets

`internal/release` defines seven default targets, and `ParseTarget` rejects every other platform/architecture pair:

| Target | Release binary | Native CI verification | Package-manager integration |
| --- | --- | --- | --- |
| windows/amd64 | `dx-bootstrap-windows-amd64.exe` | Yes | SQLite through Chocolatey; 7-Zip through WinGet and Scoop |
| windows/arm64 | `dx-bootstrap-windows-arm64.exe` | Yes | None |
| macos/amd64 | `dx-bootstrap-macos-amd64` | Yes | None |
| macos/arm64 | `dx-bootstrap-macos-arm64` | Yes | actionlint through Homebrew |
| linux/amd64 | `dx-bootstrap-linux-amd64` | Yes | Ninja through APT, DNF, YUM, Pacman, Zypper, and APK in containers |
| linux/arm64 | `dx-bootstrap-linux-arm64` | Yes | None |
| freebsd/amd64 | `dx-bootstrap-freebsd-amd64` | No; cross-built and ELF-validated | Ninja through `pkg` in a FreeBSD 15.1 VM |

The six Windows/macOS/Linux pairs run native Go tests, `go vet`, and catalog validation in CI. The release generator cross-builds all seven targets and validates the FreeBSD binary's ELF OS ABI. The package-manager workflow runs the FreeBSD binary inside a FreeBSD virtual machine, so FreeBSD amd64 has live install coverage without a native CI runner. Package-manager coverage is one tool per manager, not a sweep of the catalog. See [release process](release-process.md) for the workflow details.

## Architectures

`runtime.GOARCH` is mapped to a catalog architecture: `amd64`, `arm64`, `386`, `arm`, and `riscv64` are recognized, and other values pass through unchanged. Manifest validation accepts those same five values, but every embedded manifest currently declares only `amd64` or `arm64`, and every release target is `amd64` or `arm64`. A machine reporting `386`, `arm`, or `riscv64` can be detected, yet no catalog tool declares it.

Architecture declarations differ by operating system:

| OS | Declared for both architectures | amd64 only | arm64 only |
| --- | ---: | ---: | ---: |
| Windows | 111 | 78 | 0 |
| macOS | 143 | 0 | 73 |
| Linux | 210 | 7 | 0 |
| BSD | 7 | 3 | 0 |

This is why the same OS can have very different per-architecture counts. Within macOS, arm64 has 216 direct routes and amd64 has 143, because Apple Silicon is the only macOS architecture many upstream projects still publish. Windows arm64 is the thinnest target overall at 111.

## Operating system and distribution detection

- `windows` maps to Windows, `darwin` to macOS, and `linux` to Linux.
- `freebsd`, `openbsd`, `netbsd`, and `dragonfly` all map to the BSD family. The distribution string is the lowercase Go OS name, so only `freebsd` enables package commands.
- On Linux, `/etc/os-release` is read and only `ID` and `VERSION_ID` are kept. Quotes are stripped and `ID` is lowercased. The result looks like `ubuntu 24.04` or `alpine`. A missing or unreadable file yields `unknown Linux distribution`.
- The shell is taken from `SHELL`, then `ComSpec`, then `PowerShell` on Windows when `PSModulePath` is set, otherwise `unknown`. Shell detection does not affect install routes.

## Linux distribution families

The first whitespace-separated field of the distribution string selects the preferred package-manager order. Because the string starts with `ID`, the family is decided by `ID` alone.

| `/etc/os-release` ID values | Preferred manager order |
| --- | --- |
| `debian`, `ubuntu`, `linuxmint`, `pop`, `elementary`, `raspbian` | APT, DNF, YUM, Pacman, Zypper, APK, Android SDK, Espressif EIM, Homebrew |
| `fedora`, `rhel`, `centos`, `rocky`, `almalinux` | DNF, YUM, APT, Pacman, Zypper, APK, Android SDK, Espressif EIM, Homebrew |
| `arch`, `manjaro`, `endeavouros` | Pacman, APT, DNF, YUM, Zypper, APK, Android SDK, Espressif EIM, Homebrew |
| `opensuse`, `opensuse-leap`, `opensuse-tumbleweed`, `sles` | Zypper, APT, DNF, YUM, Pacman, APK, Android SDK, Espressif EIM, Homebrew |
| `alpine` | APK, APT, DNF, YUM, Pacman, Zypper, Android SDK, Espressif EIM, Homebrew |
| Anything else, or unreadable | APT, DNF, YUM, Pacman, Zypper, APK, Android SDK, Espressif EIM, Homebrew |

The family only changes the preference. Every manager in the list is still considered, in order, and a manager is used only if its executable is already on `PATH`.

## Package-manager detection

Detection requires the manager executable on `PATH`. DX does not install package managers, add repositories, or refresh them.

| Manager | Executable | Allowed scope | Privilege flag |
| --- | --- | --- | --- |
| WinGet | `winget` | user or system | Set for system scope |
| Scoop | `scoop` | user | No |
| Chocolatey | `choco` | system | Always |
| Homebrew | `brew` | user | No |
| MacPorts | `port` | system | Always |
| APT | `apt-get` | system | Always |
| DNF | `dnf` | system | Always |
| YUM | `yum` | system | Always |
| Pacman | `pacman` | system | Always |
| Zypper | `zypper` | system | Always |
| APK | `apk` | system | Always |
| FreeBSD `pkg` | `pkg` | system | Always |
| Android SDK | `sdkmanager` | user | No |
| Espressif EIM | `eim` | user | No |

The detection order per OS is:

- Windows: WinGet, Scoop, Chocolatey, Android SDK, Espressif EIM.
- macOS: Homebrew, MacPorts, Android SDK, Espressif EIM.
- Linux: the family order above, which places Homebrew last.
- BSD: `pkg` on FreeBSD only; no managers on other BSD systems.

The first manager found is the preferred one, but detection does not stop there: every other manager in the order that is also present is returned too. A plan can therefore choose between them, and the manifest must declare a route for the chosen manager. Android SDK and Espressif EIM are detected for installs but excluded from package-inventory queries.

## Scope and privilege behavior

Install scope is validated per manager. WinGet accepts either scope: user scope passes `--scope user`, and system scope passes `--scope machine` and sets the privilege flag. Scoop, Homebrew, Android SDK, and Espressif EIM are user-scope only. Chocolatey, MacPorts, APT, DNF, YUM, Pacman, Zypper, APK, and FreeBSD `pkg` are system-scope only.

On non-Windows systems, a command that needs privilege and is not already running as root is wrapped with `sudo` when available, otherwise `doas`. If neither exists, the command runs unwrapped and the resulting permission failure is reported. On Windows no Unix wrapper is added; elevation is the package manager's or the user's responsibility, for example an elevated shell for Chocolatey. Package-manager prompts remain visible, and DX does not hide them.

## Current catalog coverage

`go run ./cmd/catalog-check -matrix` validates 221 tools, 18 profiles, and 1,103 platform/architecture install paths, then compares every catalog tool with the declared routes and native alternatives for the six Windows, macOS, and Linux release targets. The matrix does not cover BSD.

| Target | Direct routes | Native alternatives | No route or alternative |
| --- | ---: | ---: | ---: |
| Windows amd64 | 189 | 6 | 26 |
| Windows arm64 | 111 | 5 | 105 |
| macOS amd64 | 143 | 6 | 72 |
| macOS arm64 | 216 | 5 | 0 |
| Linux amd64 | 217 | 4 | 0 |
| Linux arm64 | 210 | 4 | 7 |

Each row sums to 221. A direct route means the manifest declares that OS/architecture pair. An alternative means the tool itself does not, but a declared replacement tool does. The Linux arm64 gap is `android-build-tools`, `android-emulator`, `android-platform-tools`, `android-sdk-command-line-tools`, `cypress`, `flutter`, and `vagrant`. The command prints the complete missing list for every target.

These are manifest-route counts. They do not claim that a package manager, network, or upstream project has been exercised on every machine. A tool with no route and no alternative is reported as unsupported for that target, not as missing.

## Native alternatives

An alternative is a separate catalog tool, not a compatibility layer. DX shows the reason during planning, and the original tool remains unsupported on that platform.

| Tool | OS | Alternative | Architectures | Reason |
| --- | --- | --- | --- | --- |
| `ansible` | Windows | `powershell` | All | Automation, but Ansible playbooks do not run. |
| `aspnetcore-runtime-10` | Linux, macOS | `dotnet-sdk-10` | All | The SDK includes the runtime and build tools. |
| `cpanminus` | macOS | `perl` | All | Perl has `cpan`, not the cpanminus interface. |
| `cpanminus` | Windows | `perl` | amd64 | Same limitation. |
| `dotnet-runtime-10` | Linux | `dotnet-sdk-10` | All | The SDK includes the runtime. |
| `git-credential-manager` | Windows | `git` | amd64, arm64 | Git for Windows bundles a compatible, possibly older, version. |
| `msvc-build-tools` | Linux, macOS | `clang` | All | A native compiler, without the MSVC ABI or Visual Studio workloads. |
| `openjdk-25` | macOS | `temurin-jdk-25` | amd64 | The same Java 25 toolchain from another distribution. |
| `openjdk-25` | Windows | `temurin-jdk-25` | amd64, arm64 | Same. |
| `riscv-gnu-toolchain` | macOS, Windows | `clang` | All | Clang can target RISC-V but lacks the GNU utilities, debugger, and sysroot. |
| `temurin-jdk-25` | Linux | `openjdk-25` | All | The same Java 25 toolchain from another distribution. |
| `valgrind` | macOS, Windows | `clang` | All | AddressSanitizer is not a Valgrind drop-in. |

## Windows Subsystem for Linux

There is no WSL-specific code path. Go reports `linux`, `/etc/os-release` identifies the distribution, and DX uses the Linux amd64 or arm64 release binary. A WSL distribution is treated exactly like the Linux distribution it contains.

Because the Linux manager order contains only Linux managers and Homebrew, a WinGet, Scoop, or Chocolatey installation on the Windows side is not used from inside WSL even if interop puts those executables on `PATH`. System package installs inside WSL follow the normal Linux privilege rules and usually need `sudo`.

## BSD boundaries

The BSD value groups four systems, but only FreeBSD has an adapter. FreeBSD is the only BSD release and integration target. On OpenBSD, NetBSD, and DragonFly, detection succeeds but the manager list is empty, and inventory marks BSD tools unsupported unless the distribution is `freebsd`. Ten tools declare BSD support (seven for both architectures, three for amd64 only), yet their BSD routes are installable only on FreeBSD.

## Inventory and verification boundaries

Inventory checks executable names on `PATH` plus a bounded set of standard locations, including common JDK, Python, Node version-manager, Scoop-version, Homebrew Cellar, and versioned DX user-install paths. It does not scan the whole disk, so nonstandard locations can be missed.

| Manager | Local inventory source |
| --- | --- |
| APT | `dpkg-query -W` |
| DNF, YUM, Zypper | `rpm -qa` |
| Pacman | `pacman -Q` |
| APK | `apk info -v` |
| MacPorts | `port -q installed` |
| FreeBSD `pkg` | `pkg query` |
| Homebrew | `brew info --json=v2 --installed` |
| WinGet | `winget export` into a temporary file, bounded to 8 MiB and 50,000 records |
| Scoop, Chocolatey | Local package metadata |

Each query has a 15-second timeout, at most four run concurrently, stdout is capped at 8 MiB, and stderr at 16 KiB. A failed query produces a warning and marks the manager uncertain. Its tools stay unknown, never absent. A package record without a discoverable executable is also kept as unknown.

Health checks run each manifest's declared version command and verify the detected architecture where supported. They do not run a tool-specific build or runtime probe. Direct artifact installs and registry installs are declared per manifest, and neither capability implies universal support. See [tool catalog](tool-catalog.md) for the full tool list and [architecture](architecture.md) for the runtime flow.
