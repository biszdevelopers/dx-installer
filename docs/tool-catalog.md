# Embedded tool catalog

The embedded catalog contains 221 tool manifests and 18 profiles. `go run ./cmd/bootstrap catalog` prints the complete current list as a table, and `go run ./cmd/bootstrap catalog --json` emits the same data as JSON. Source manifests are in `internal/catalog/data/tools/`, profiles are in `internal/catalog/data/profiles/`, and `go run ./cmd/catalog-check` validates both.

## Catalog structure

A manifest is one YAML file decoded into typed Go structures with strict field checking. It declares:

- An `id` (lowercase, up to 64 characters), a display name, a description, tags, and a dotted category such as `javascript.testing` or `cpp.build-system`.
- A version channel and an upgrade policy. Every manifest uses `never_automatically`, so DX never upgrades a tool on its own.
- Executables, version arguments, an optional health pattern, and an optional `provided_by` note for tools supplied by another runtime.
- Common and per-OS dependencies, conflicts, and supported OS/architecture pairs.
- Installer entries, registry entries, and direct artifacts.

Installer sources fall into four kinds:

- OS package managers: WinGet, Scoop, Chocolatey, Homebrew, MacPorts, APT, DNF, YUM, Pacman, Zypper, APK, and FreeBSD `pkg`.
- Special-purpose vendor managers: Android SDK `sdkmanager` and Espressif EIM `eim`.
- Exact-version registry installs: npm, PyPI, Go modules, and Cargo. These use catalog-pinned versions and temporary caches.
- Direct archives pinned by SHA-256: ZIP, tar.gz, tar.xz, and 7z, limited to exact OS/architecture entries.

Manifests cannot contain arbitrary shell fragments. The loader rejects unknown fields, invalid manager/platform/scope combinations, malformed artifact metadata, duplicate IDs, missing dependencies, dependency cycles, and any declared OS/architecture without a matching install source.

### Composition

| Item | Count |
| --- | ---: |
| Tool manifests | 221 |
| Profiles | 18 |
| Declared platform/architecture paths | 1,103 |
| Package-manager installers | 506 (390 user scope, 116 system scope) |
| Registry installers | 178, across 59 tools |
| Direct artifact entries | 25, across 7 tools |
| Native alternative declarations | 16 |
| Bundled or runtime-provided version channels | 11 |

| Manager | Installers |
| --- | ---: |
| Homebrew | 275 |
| Scoop | 89 |
| APT | 35 |
| WinGet | 26 |
| DNF | 15 |
| Pacman | 14 |
| Android SDK | 11 |
| FreeBSD `pkg` | 9 |
| Zypper | 9 |
| APK | 8 |
| Chocolatey | 6 |
| MacPorts | 5 |
| Espressif EIM | 3 |
| YUM | 1 |

| Registry ecosystem | Installers |
| --- | ---: |
| npm | 81 |
| PyPI | 60 |
| Go modules | 22 |
| Cargo | 15 |

Artifact formats: tar.gz 11, ZIP 9, tar.xz 4, 7z 1. The eleven bundled or provided tools are `npm` and `pip`, three SDK-bundled .NET tools (`dotnet-format`, `nuget-tooling`, `roslyn-tools`), and six runtime-provided tools (`bundler`, `fsharp`, `mix`, `rscript`, `rubygems`, `swift-package-manager`).

## Profiles

Profiles are editable selections, not installs. Applying one changes which tools are selected; nothing runs until a plan is approved. `complete` selects every manifest for review.

| Profile | Name | Tools | Contents |
| --- | --- | ---: | --- |
| `additional-languages` | Additional languages | 21 | lua, luarocks, opam, clojure, leiningen, cabal-install, haskell-stack, nim, crystal, odin, groovy, zls, mix, r, rscript, perl, cpanminus, gfortran, flang, vlang, fsharp |
| `api` | API and protocol tooling | 7 | protobuf, buf, grpcurl, grpcui, openapi-generator, redocly-cli, gql |
| `complete` | Complete catalog | 221 | Every manifest |
| `database` | Database clients | 7 | sqlite, postgresql-client, mysql-client, mariadb-client, redis-cli, mongosh, duckdb |
| `devops` | DevOps tooling | 17 | docker-cli, docker-compose, podman, kubectl, helm, terraform, opentofu, ansible, packer, vagrant, aws-cli, azure-cli, gcloud-cli, wrangler, flyctl, railway-cli, supabase |
| `dotnet` | .NET development | 6 | dotnet-sdk-10, fsharp, dotnet-format, nuget-tooling, roslyn-tools, powershell |
| `embedded` | Embedded development | 11 | arduino-cli, arm-none-eabi-gcc, avrdude, gcc, clang, esp-idf, openocd, platformio-core, riscv-gnu-toolchain, west, qemu-system |
| `essential` | Essential | 7 | git, github-cli, glab, jj, git-lfs, git-filter-repo, git-credential-manager |
| `full-stack` | Full-stack | 18 | git, github-cli, nodejs-lts, bun, python, uv, php, composer, phpstan, php-code-sniffer, php-cs-fixer, ruby, rubygems, bundler, rubocop, sqlite, postgresql-client, docker-cli |
| `go` | Go | 7 | go, gopls, golangci-lint, staticcheck, gofumpt, govulncheck, delve |
| `java` | Java | 14 | temurin-jdk-25, openjdk-21, openjdk-27, maven, gradle, scala, sbt, coursier, ant, checkstyle, spotless-cli, clojure, leiningen, groovy |
| `mobile` | Mobile development | 7 | adb, android-build-tools, android-emulator, android-platform-tools, android-sdk-command-line-tools, fastboot, flutter |
| `python` | Python | 17 | python, pip, uv, pipx, virtualenv, poetry, pdm, hatch, pixi, mypy, pyright, pytest, tox, nox, coverage, hypothesis, jupyterlab |
| `rust` | Rust | 10 | rustup, rustc, cargo, rustfmt, clippy, cargo-nextest, cargo-audit, cargo-deny, cargo-watch, cargo-expand |
| `security` | Security and code quality | 14 | trivy, gitleaks, shellcheck, shfmt, actionlint, syft, grype, checkov, hadolint, pre-commit, osv-scanner, semgrep, markdownlint-cli2, yamllint |
| `swift` | Swift | 2 | swift, swift-package-manager |
| `systems-programming` | Systems programming | 21 | gcc, clang, mingw-w64, msvc-build-tools, cmake, ninja, make, meson, scons, openocd, bazel, cppcheck, ccache, sccache, conan, mold, valgrind, clang-format, clang-tidy, include-what-you-use, lld |
| `web-development` | Web development | 29 | nodejs-lts, npm, pnpm, yarn, typescript, tsx, ts-node, eslint, prettier, vitest, jest, playwright, cypress, changesets-cli, semantic-release, turborepo, bun, vite, esbuild, webpack, oxlint, oxfmt, nx, biome, rollup, wrangler, railway-cli, python, uv |

## Tool list

Platform letters: `W` Windows, `M` macOS, `L` Linux, `B` BSD. A letter without a suffix means both amd64 and arm64 are declared; `(a)` means amd64 only and `(r)` means arm64 only. `B` installs are FreeBSD only. A letter means the manifest declares that pair and has a matching install source, not that the install has been live-tested.

### Languages and toolchains

| Tool | Name | Category | Platforms |
| --- | --- | --- | --- |
| `leiningen` | Leiningen | `clojure.build` | W(a) M(r) L |
| `clojure` | Clojure CLI | `clojure.runtime` | M(r) L |
| `clang-tidy` | clang-tidy | `cpp.analysis` | W M L |
| `cppcheck` | Cppcheck | `cpp.analysis` | W(a) M(r) L |
| `include-what-you-use` | Include What You Use | `cpp.analysis` | M(r) L |
| `bazel` | Bazel | `cpp.build` | W(a) M(r) L |
| `ccache` | ccache | `cpp.build` | W M(r) L |
| `sccache` | sccache | `cpp.build` | W M(r) L |
| `cmake` | CMake | `cpp.build-system` | W M L B |
| `make` | GNU Make | `cpp.build-system` | W(a) M(r) L |
| `meson` | Meson | `cpp.build-system` | W(a) M(r) L |
| `ninja` | Ninja | `cpp.build-system` | W M L B |
| `scons` | SCons | `cpp.build-system` | W M L |
| `clang` | Clang | `cpp.compiler` | W M L B |
| `gcc` | GCC | `cpp.compiler` | W(a) M L |
| `mingw-w64` | MinGW-w64 | `cpp.compiler` | W(a) M L |
| `msvc-build-tools` | MSVC Build Tools | `cpp.compiler` | W(a) |
| `gdb` | GNU Debugger | `cpp.debugger` | W(a) M L |
| `lldb` | LLDB | `cpp.debugger` | W M L |
| `valgrind` | Valgrind | `cpp.debugging` | L |
| `clang-format` | clang-format | `cpp.formatter` | W M L |
| `lld` | LLD | `cpp.linker` | W M L |
| `mold` | mold | `cpp.linker` | W(a) M(r) L |
| `vcpkg` | vcpkg CLI | `cpp.package-manager` | W(a) M L |
| `conan` | Conan | `cpp.packages` | W M L |
| `crystal` | Crystal | `crystal.compiler` | W(a) M(r) L |
| `dart` | Dart | `dart.runtime` | W M L |
| `roslyn-tools` | Roslyn Compiler Tooling | `dotnet.compiler` | W M L |
| `fsharp` | F# | `dotnet.language` | W M L |
| `nuget-tooling` | NuGet Tooling | `dotnet.package-management` | W M L |
| `dotnet-format` | dotnet-format | `dotnet.quality` | W M L |
| `aspnetcore-runtime-10` | ASP.NET Core Runtime 10 | `dotnet.runtime` | W |
| `dotnet-runtime-10` | .NET Runtime 10 | `dotnet.runtime` | W M |
| `dotnet-sdk-10` | .NET SDK 10 | `dotnet.sdk` | W M L |
| `mix` | Mix | `elixir.build` | W(a) M L |
| `elixir` | Elixir | `elixir.runtime` | W(a) M L |
| `platformio-core` | PlatformIO Core | `embedded.build` | W(a) M L |
| `arm-none-eabi-gcc` | ARM GNU Toolchain | `embedded.cross-compiler` | M L |
| `openocd` | OpenOCD | `embedded.debugger` | W(a) M L |
| `qemu-system` | QEMU system emulators | `embedded.emulator` | W M(r) L |
| `esp-idf` | ESP-IDF | `embedded.framework` | W(a) M L |
| `esp-idf-installation-manager` | ESP-IDF Installation Manager | `embedded.installer` | W(a) M L |
| `avrdude` | AVRDUDE | `embedded.programmer` | W(a) M(r) L |
| `riscv-gnu-toolchain` | RISC-V GNU Toolchain | `embedded.toolchain` | L |
| `arduino-cli` | Arduino CLI | `embedded.tooling` | M L |
| `west` | Zephyr west | `embedded.tooling` | W M L |
| `zephyr-sdk` | Zephyr SDK | `embedded.tooling` | W(a) M(r) L |
| `erlang` | Erlang/OTP | `erlang.runtime` | W(a) M L |
| `flang` | Flang | `fortran.compiler` | M(r) L |
| `gfortran` | GNU Fortran | `fortran.compiler` | M(r) L |
| `delve` | Delve | `go.debugging` | W(a) M L |
| `gopls` | gopls | `go.development` | W M L |
| `gofumpt` | gofumpt | `go.formatting` | W M L |
| `golangci-lint` | golangci-lint | `go.quality` | W M(r) L |
| `staticcheck` | Staticcheck | `go.quality` | W M L |
| `go` | Go | `go.runtime` | W M L B |
| `govulncheck` | govulncheck | `go.security` | W M L B(a) |
| `groovy` | Groovy | `groovy.runtime` | W(a) M(r) L |
| `haskell-stack` | Stack | `haskell.build` | W(a) M(r) L |
| `ghc` | GHC | `haskell.compiler` | M L |
| `cabal-install` | Cabal | `haskell.package-manager` | M(r) L |
| `ant` | Apache Ant | `java.build` | W(a) M(r) L |
| `gradle` | Gradle | `java.build-system` | W(a) M L |
| `maven` | Apache Maven | `java.build-system` | W(a) M L |
| `spotless-cli` | Spotless CLI | `java.formatting` | W(a) M L |
| `checkstyle` | Checkstyle | `java.quality` | M(r) L |
| `openjdk-21` | OpenJDK 21 | `java.runtime` | W M L |
| `openjdk-25` | OpenJDK 25 | `java.runtime` | M(r) L |
| `openjdk-27` | OpenJDK 27 | `java.runtime` | W(a) M(r) L |
| `temurin-jdk-25` | Eclipse Temurin JDK 25 | `java.runtime` | W M |
| `esbuild` | esbuild | `javascript.build` | W M L |
| `nx` | Nx | `javascript.build` | W M L |
| `rollup` | Rollup | `javascript.build` | W M L |
| `turborepo` | Turborepo | `javascript.build` | W M L |
| `webpack` | Webpack CLI | `javascript.build` | W M L |
| `typescript` | TypeScript | `javascript.compiler` | W M L |
| `vite` | Vite | `javascript.development` | W M L |
| `oxfmt` | oxfmt | `javascript.formatting` | W M(r) L |
| `prettier` | Prettier | `javascript.formatting` | W M L |
| `npm` | npm | `javascript.package-manager` | W M L |
| `pnpm` | pnpm | `javascript.package-manager` | W M L |
| `yarn` | Yarn Classic | `javascript.package-manager` | W M L |
| `biome` | Biome | `javascript.quality` | W M(r) L |
| `eslint` | ESLint | `javascript.quality` | W M L |
| `oxlint` | oxlint | `javascript.quality` | W M(r) L |
| `changesets-cli` | Changesets CLI | `javascript.release` | W M L |
| `semantic-release` | semantic-release | `javascript.release` | W M L |
| `bun` | Bun | `javascript.runtime` | W(a) M L |
| `nodejs-lts` | Node.js LTS | `javascript.runtime` | W M L |
| `ts-node` | ts-node | `javascript.runtime` | W M L |
| `tsx` | tsx | `javascript.runtime` | W M L |
| `cypress` | Cypress CLI | `javascript.testing` | W(a) M L(a) |
| `jest` | Jest | `javascript.testing` | W M L |
| `playwright` | Playwright | `javascript.testing` | W M L |
| `vitest` | Vitest | `javascript.testing` | W M L |
| `julia` | Julia | `julia.runtime` | W(a) M(r) L |
| `kotlin` | Kotlin | `kotlin.compiler` | W(a) M(r) L |
| `luarocks` | LuaRocks | `lua.package-manager` | W(a) M(r) L |
| `lua` | Lua | `lua.runtime` | W(a) M(r) L |
| `adb` | Android Platform Tools | `mobile.android` | W(a) M L |
| `android-build-tools` | Android SDK Build Tools 36.0.0 | `mobile.android` | W(a) M L(a) |
| `android-emulator` | Android Emulator | `mobile.android` | W(a) M L(a) |
| `android-platform-tools` | Android Platform Tools | `mobile.android` | W(a) M L(a) |
| `android-sdk-command-line-tools` | Android SDK Command-Line Tools | `mobile.android` | W(a) M L(a) |
| `fastboot` | Fastboot | `mobile.android` | W(a) M L |
| `flutter` | Flutter SDK | `mobile.framework` | W(a) M L(a) |
| `nim` | Nim | `nim.compiler` | M(r) L |
| `ocaml` | OCaml | `ocaml.compiler` | M(r) L |
| `opam` | opam | `ocaml.package-manager` | W(a) M(r) L |
| `odin` | Odin | `odin.compiler` | M(r) L |
| `cpanminus` | cpanminus | `perl.package-manager` | L |
| `perl` | Perl | `perl.runtime` | W(a) M L |
| `php-cs-fixer` | PHP CS Fixer | `php.formatter` | M(r) L |
| `composer` | Composer | `php.package-manager` | W(a) M(r) L |
| `php-code-sniffer` | PHP_CodeSniffer | `php.quality` | M(r) L |
| `phpstan` | PHPStan | `php.quality` | M(r) L |
| `php` | PHP | `php.runtime` | W(a) M L |
| `virtualenv` | virtualenv | `python.environments` | W M L |
| `jupyterlab` | JupyterLab | `python.notebooks` | W M L |
| `pip` | pip | `python.package-manager` | W M L |
| `pipx` | pipx | `python.package-manager` | W M L |
| `pixi` | Pixi | `python.package-manager` | W M(r) L |
| `uv` | uv | `python.package-manager` | W M L |
| `hatch` | Hatch | `python.packages` | W M L |
| `pdm` | PDM | `python.packages` | W M L |
| `poetry` | Poetry | `python.packages` | W(a) M(r) L |
| `ruff` | Ruff | `python.quality` | W M(r) L |
| `python` | Python 3 | `python.runtime` | W M L |
| `coverage` | Coverage.py | `python.testing` | W M L |
| `hypothesis` | Hypothesis | `python.testing` | W M L |
| `nox` | Nox | `python.testing` | W M L |
| `pytest` | pytest | `python.testing` | W M L |
| `tox` | tox | `python.testing` | W M L |
| `mypy` | mypy | `python.typing` | W M L |
| `pyright` | Pyright | `python.typing` | W M L |
| `r` | R | `r.runtime` | W(a) M(r) L |
| `rscript` | Rscript | `r.runtime` | W(a) M(r) L |
| `bundler` | Bundler | `ruby.package-manager` | W M L |
| `rubygems` | RubyGems | `ruby.package-manager` | W M L |
| `rubocop` | RuboCop | `ruby.quality` | M(r) L |
| `ruby` | Ruby | `ruby.runtime` | W M L |
| `rustc` | rustc | `rust.compiler` | W M L |
| `cargo-expand` | cargo-expand | `rust.development` | W M L |
| `cargo-watch` | cargo-watch | `rust.development` | W M L |
| `rustfmt` | rustfmt | `rust.formatter` | W M L |
| `clippy` | Clippy | `rust.linter` | W M L |
| `cargo` | Cargo | `rust.package-manager` | W M L |
| `cargo-audit` | cargo-audit | `rust.security` | W M L |
| `cargo-deny` | cargo-deny | `rust.security` | W M L |
| `cargo-nextest` | cargo-nextest | `rust.testing` | W M L |
| `rustup` | Rustup | `rust.toolchain` | W M L |
| `sbt` | sbt | `scala.build` | W(a) M(r) L |
| `scala` | Scala | `scala.compiler` | W(a) M(r) L |
| `coursier` | Coursier | `scala.package-manager` | M(r) L |
| `powershell` | PowerShell | `shell.runtime` | W M L |
| `swift` | Swift | `swift.compiler` | W M L |
| `swift-package-manager` | Swift Package Manager | `swift.package-manager` | W M L |
| `seven-zip` | 7-Zip | `system.archive` | W(a) M L |
| `vlang` | V | `v.language` | M L |
| `git` | Git | `vcs.client` | W M L B |
| `github-cli` | GitHub CLI | `vcs.client` | W M L B |
| `git-lfs` | Git LFS | `vcs.extension` | W M L B(a) |
| `git-credential-manager` | Git Credential Manager | `version-control.credentials` | M L |
| `glab` | GitLab CLI | `version-control.forge` | W(a) M(r) L |
| `git-filter-repo` | git-filter-repo | `version-control.history` | W(a) M(r) L |
| `jj` | Jujutsu | `version-control.tools` | W(a) M(r) L |
| `openssh-client` | OpenSSH Client | `version-control.transport` | W M L B(a) |
| `zig` | Zig | `zig.compiler` | W M(r) L |
| `zls` | ZLS | `zig.language-server` | M(r) L |

### Database clients

| Tool | Name | Category | Platforms |
| --- | --- | --- | --- |
| `duckdb` | DuckDB | `database.client` | W M(r) L |
| `mariadb-client` | MariaDB Client | `database.client` | M L |
| `mongosh` | MongoDB Shell | `database.client` | M(r) L |
| `mysql-client` | MySQL client | `database.client` | M L |
| `postgresql-client` | PostgreSQL Client | `database.client` | W(a) M L |
| `redis-cli` | Redis CLI | `database.client` | W(a) M L |
| `sqlite` | SQLite CLI | `database.client` | W M L B |

### API and protocol tooling

| Tool | Name | Category | Platforms |
| --- | --- | --- | --- |
| `gql` | GraphQL CLI | `api.graphql` | W M L |
| `grpcui` | grpcui | `api.grpc` | W M L |
| `grpcurl` | grpcurl | `api.grpc` | W M L |
| `openapi-generator` | OpenAPI Generator | `api.openapi` | M(r) L |
| `redocly-cli` | Redocly CLI | `api.openapi` | W M L |
| `buf` | Buf CLI | `api.protobuf` | W(a) M(r) L |
| `protobuf` | Protocol Buffers compiler | `api.protobuf` | M(r) L |

### Containers, DevOps, and infrastructure

| Tool | Name | Category | Platforms |
| --- | --- | --- | --- |
| `docker-cli` | Docker CLI | `containers.client` | W(a) M L |
| `docker-compose` | Docker Compose | `containers.compose` | W(a) M(r) L |
| `podman` | Podman | `containers.engine` | W M(r) L |
| `supabase` | Supabase CLI | `devops.backend` | W M L |
| `aws-cli` | AWS CLI | `devops.cloud` | W(a) M(r) L |
| `azure-cli` | Azure CLI | `devops.cloud` | W(a) M L |
| `flyctl` | Fly.io CLI | `devops.cloud` | W M(r) L |
| `gcloud-cli` | Google Cloud CLI | `devops.cloud` | W(a) M L |
| `railway-cli` | Railway CLI | `devops.cloud` | W M L |
| `wrangler` | Cloudflare Wrangler | `devops.cloud` | W M L |
| `ansible` | Ansible CLI | `devops.configuration` | M(r) L |
| `opentofu` | OpenTofu | `devops.infrastructure` | W M L |
| `packer` | Packer | `devops.infrastructure` | W(a) M L |
| `terraform` | Terraform | `devops.infrastructure` | W(a) M L |
| `helm` | Helm | `devops.kubernetes` | W M(r) L |
| `vagrant` | Vagrant | `devops.virtualization` | W(a) M L(a) |
| `kubectl` | kubectl | `infrastructure.kubernetes` | W(a) M L |

### Security and code quality

| Tool | Name | Category | Platforms |
| --- | --- | --- | --- |
| `actionlint` | actionlint | `quality.ci` | W M L |
| `shellcheck` | ShellCheck | `quality.shell` | W(a) M L |
| `shfmt` | shfmt | `quality.shell` | W(a) M(r) L |
| `semgrep` | Semgrep | `security.analysis` | W(a) M(r) L |
| `yamllint` | yamllint | `security.configuration` | W M L |
| `hadolint` | Hadolint | `security.container` | W(a) M L |
| `checkov` | Checkov | `security.iac` | W M L |
| `markdownlint-cli2` | markdownlint-cli2 | `security.markdown` | W M L |
| `pre-commit` | pre-commit | `security.quality` | W M L |
| `syft` | Syft | `security.sbom` | W M(r) L |
| `trivy` | Trivy | `security.scanner` | W(a) M L |
| `gitleaks` | Gitleaks | `security.secrets` | W M L |
| `grype` | Grype | `security.vulnerability` | W(a) M(r) L |
| `osv-scanner` | OSV-Scanner | `security.vulnerability` | W M(r) L |

### Documentation

| Tool | Name | Category | Platforms |
| --- | --- | --- | --- |
| `doxygen` | Doxygen | `documentation.api` | M L |
| `mdbook` | mdBook | `documentation.books` | W(a) M L |
| `pandoc` | Pandoc | `documentation.conversion` | W(a) M(r) L |
| `plantuml` | PlantUML | `documentation.diagrams` | M(r) L |
| `graphviz` | Graphviz | `documentation.graphing` | W(a) M(r) L |
| `lychee` | lychee | `documentation.links` | W(a) M L |
| `vale` | Vale | `documentation.lint` | W(a) M(r) L |

## Coverage and verification

The checker validates 1,103 platform/architecture paths across 221 tools. The matrix for the six Windows/macOS/Linux targets leaves macOS arm64 and Linux amd64 fully covered (216 and 217 direct routes plus 5 and 4 native alternatives), and has its largest gaps on Windows arm64 (105 tools with neither a route nor an alternative) and macOS amd64 (72). Windows amd64 has 189 direct routes, 6 alternatives, and 26 uncovered tools; Linux arm64 has 210 direct routes, 4 alternatives, and 7 uncovered tools. See [platform support](platform-support.md) for the exact per-target counts and the missing-tool lists.

Three kinds of support must not be confused:

- Declared routes: a manifest names an OS/architecture pair and an installer, registry entry, or artifact for it. The catalog checker enforces this.
- Native alternatives: a separate catalog tool covers the platform, with a stated limitation. The original tool is still unsupported there.
- Live CI coverage: only the package-manager workflow actually installs a tool. It covers Ninja through APT, DNF, YUM, Pacman, Zypper, APK, and FreeBSD `pkg`; SQLite through Chocolatey; 7-Zip through WinGet and Scoop on Windows amd64; and actionlint through Homebrew on macOS arm64.

Everything else in the catalog is declared, not live-tested. Registry installs and direct artifacts use exact catalog pins and hashes, but the CI matrix does not exercise every tool and manager combination.

## Adding or changing a tool

Verify each package identifier and source against maintained upstream or package-manager metadata, check the publisher and scope, declare only tested platform mappings, update the relevant profiles, add focused validation coverage, and run `go run ./cmd/catalog-check`. See [adding tools](adding-tools.md) and [manifest authoring](manifest-authoring.md) for the full procedure.
