# Regional download behavior

DX uses local operating-system region, locale, and time-zone settings as best-effort signals when it decides whether a catalog-declared regional mirror may be used. It does not use IP geolocation, contact a location service, or send telemetry. These settings describe user preferences and are not proof of network location. The implementation lives in `internal/regional`.

This page covers the signal sources, the exact classification rules, how conflicting signals are represented and resolved, and what the resulting decision changes in a plan. For the full source ordering see [package managers and download sources](source-selection.md).

## Signals DX reads

`Detect` collects at most five signals. Each candidate value is trimmed and skipped when empty.

| Signal source | Where the value comes from | Platform notes |
| --- | --- | --- |
| `operating-system-region` | Windows registry value `LocaleName` under `HKEY_CURRENT_USER\Control Panel\International` | Read only on Windows. On macOS, Linux, and BSD this signal is empty. |
| `locale/LC_ALL` | `LC_ALL` environment variable | All platforms |
| `locale/LC_MESSAGES` | `LC_MESSAGES` environment variable | All platforms |
| `locale/LANG` | `LANG` environment variable | All platforms |
| `time-zone` | `TZ` environment variable when set, otherwise the name of the local time zone reported by the Go runtime (`time.Now().Location().String()`) | All platforms |

A registry read failure, a missing registry value, or an unset environment variable simply produces no signal. Nothing is inferred from the absence of a value.

## How locale values are classified

`classifyLocale` applies the same rules to the Windows registry locale and to `LC_ALL`, `LC_MESSAGES`, and `LANG`:

1. Trim whitespace and convert to lower case.
2. Treat `c`, `posix`, and the empty string as unknown.
3. Replace `-` with `_` and split on `_`.
4. A value with fewer than two parts is unknown.
5. Take the second part and cut it at the first `.`. That region code decides the result.

| Region code | Classification |
| --- | --- |
| `CN` | mainland China |
| `US`, `CA`, `GB`, `AU`, `NZ`, `JP`, `KR`, `TW`, `HK`, `MO`, `SG`, `IN`, `DE`, `FR`, `ES`, `IT`, `BR`, `MX`, `RU`, `NL`, `SE`, `NO`, `DK`, `FI`, `PL`, `CH`, `AT`, `IE`, `ZA` | global |
| Anything else | unknown |

Only the region subtag matters, not the language. Examples:

| Value | Result | Why |
| --- | --- | --- |
| `zh_CN.UTF-8` | mainland China | region `CN` |
| `en-US` | global | region `US` |
| `zh_HK.UTF-8` | global | region `HK` is in the global list |
| `zh_TW` | global | region `TW` is in the global list |
| `de_DE` | global | region `DE` |
| `C.UTF-8` | unknown | `C` is treated as unknown |
| `zh-Hans-CN` | unknown | the second subtag is `hans`, not `cn` |

The last row is a real limitation of the algorithm: a locale that puts a script subtag before the country is not recognized. Windows `LocaleName` values are normally of the form `zh-CN` or `en-US`, but DX does not parse beyond the second subtag.

## How time zones are classified

`classifyTimezone` trims and lowercases the value:

| Match | Classification |
| --- | --- |
| Exactly `prc` | mainland China |
| Prefix `asia/shanghai`, `asia/chongqing`, `asia/urumqi`, `asia/harbin`, or `asia/beijing` | mainland China |
| Contains `/` (any other IANA zone name), or is `utc`, `gmt`, or `etc/utc` | global |
| Anything else | unknown |

Prefix matching means `Asia/Shanghai` and any zone name that starts with that string classify as mainland China. A short abbreviation such as `CST` contains no slash and is not recognized, so it is unknown.

If the local time zone name reported by the runtime is not an IANA-style name, for example on a system where it is just `Local`, the time-zone signal is unknown and contributes nothing.

## How signals are combined

Only classified signals are recorded in the result; unknown values are dropped. Each recorded signal keeps its source, raw value, and classification for display. The overall result uses this precedence:

1. If at least one signal says mainland China and at least one says global, the result is `conflicting-signals`.
2. Otherwise, if any signal says mainland China, the result is `mainland-china`.
3. Otherwise, if any signal says global, the result is `global`.
4. Otherwise the result is `unknown`.

The region is a single value from the set `unknown`, `mainland-china`, `global`, `conflicting-signals`.

## What each source policy does

The Sources screen and `--source-policy` flag select one of five policies. The internal preference names are `automatic`, `mainland-china`, `global`, `official-only`, and `official-first`.

| Policy | Regional fallback allowed? | Depends on signals? |
| --- | --- | --- |
| `automatic` | Only when the detected region is `mainland-china`; conflicting signals normally abort the plan | Yes |
| `official-only` | Never | No |
| `official-first` | Always | No |
| `mainland-china` | Always | No |
| `global` | Never | No |

Two consequences are easy to miss:

- `official-first` and `mainland-china` produce exactly the same download order. The second exists to express the choice explicitly, and neither consults the local signals.
- There is no policy that tries a mirror before the official URL. Even when fallback is allowed, the official artifact URL is attempted first.

An unknown policy value is rejected. The command layer reports `unsupported source policy "<value>"`; the regional package itself reports `source region preference is invalid`.

## Conflicting signals

When the result is `conflicting-signals` and the policy is `automatic`, DX refuses to guess. The exact error text is:

```
regional signals conflict; select Mainland China or Global manually
```

This error surfaces from the `plan` or `install` command as `dx-bootstrap: regional signals conflict; select Mainland China or Global manually`.

Choose `--source-policy mainland-china` or `--source-policy global` to resolve it, or fix the inconsistent locale or time-zone settings.

There is one exception to the abort. With `automatic` and a conflict, DX still proceeds with regional fallback disabled when every selected tool that is missing from the machine is supplied by something other than a regional mirror:

- a custom HTTPS source for that tool,
- an offline archive, including a bundle payload, for that tool, or
- a registry override matching a registry installer the tool declares for this platform.

If a missing selected tool has none of those, the plan fails with the conflict error. A package-manager route does not exempt a tool from this check, because the decision is made before package-manager availability is considered. A tool that has a custom or offline source but no catalog artifact for this platform fails with `go has no catalog-pinned archive for this platform` (using the tool's own ID).

## What AllowRegionalFallback actually does

The regional decision is reduced to a single boolean, `AllowRegionalFallback`, and passed into planning. Its effects are narrowly scoped:

1. In `internal/planning`, an artifact item sets `RegionalFallback` only when all of the following hold: fallback is allowed, the catalog artifact declares a `regional_url`, and no custom source or offline archive is configured for that tool.
2. In `internal/artifacts`, when fallback is allowed, no custom source is set, and the artifact has a regional URL, the regional URL is appended as a second download candidate. It carries the same catalog SHA-256 as the official URL and no extra allowed redirect hosts. If the active download policy was `official-only`, it is upgraded to `official-first` at this point.
3. The downloader orders candidates as official first, then regional. The regional candidate is attempted only after every attempt at the official source has failed with a retryable error.

`AllowRegionalFallback` never changes package-manager repositories, registry URLs, or the selected install method. It only affects direct archive downloads that already have a catalog-pinned regional URL.

## Mirror coverage in the catalog

Regional URLs are declared per artifact in the embedded catalog. A mirror is eligible only because it is bound to the same catalog-pinned SHA-256 digest as the official artifact, and the downloaded bytes are verified before extraction.

The current catalog declares HUST mirrors (`https://mirrors.hust.edu.cn/golang/...`) for every Go archive it supports:

| Platform | Architectures |
| --- | --- |
| Windows | amd64, arm64 |
| macOS | amd64, arm64 |
| Linux | amd64, arm64 |
| FreeBSD | amd64 |

Coverage is partial across the full tool catalog. Android SDK Command-Line Tools and Zephyr SDK have no independently verified regional mirror entry, so they use their official URLs only. DX does not guess a mirror URL or route them through a generic proxy.

## Retries, redirects, and limits

The fallback happens inside the bounded retry loop:

- At most three attempts per source by default. The downloader clamps a configured value to 1 through 5; the CLI does not expose this setting.
- A per-request timeout, 10 minutes by default. `install` accepts `--download-timeout` from 1 second to 24 hours.
- Exponential backoff from a 250 ms base, doubling up to a 30 second cap, with jitter. A server `Retry-After` header is honored up to the same 30 second cap.
- Retryable failures are HTTP 408, 429, any 5xx, network errors, and an unexpected end of the response body. Context cancellation, a deadline, and integrity failures are not retried.
- Redirects are limited to five. Each redirect must stay on HTTPS, must not add credentials, and must target the original host or a host the catalog lists for that artifact. The Go artifacts list `dl.google.com`. The regional candidate has no additional allowed hosts, so a mirror redirect must stay on the mirror host.
- A SHA-256 or signature mismatch stops the install immediately. It never falls back to another source.
- The downloader enforces a 1 GiB default limit per payload, raised to the catalog's `max_download_bytes` when larger, with a hard maximum of 8 GiB. Expanded archive size is limited separately.

## Inspecting the decision

`plan` prints the artifact source and, when fallback applies, a line such as:

```
verified regional fallback: https://mirrors.hust.edu.cn/golang/go1.27.3.windows-amd64.zip (after retryable official-source failures)
```

The Sources screen shows the detected signals and the current artifact source. Examples:

```powershell
# Show signals-derived behavior for Go (default policy).
go run ./cmd/bootstrap plan --tools go

# Ignore signals and never use a mirror.
go run ./cmd/bootstrap plan --tools go --source-policy official-only

# Force official-first ordering regardless of local signals.
go run ./cmd/bootstrap plan --tools go --source-policy official-first

# Declare the mainland China choice explicitly.
go run ./cmd/bootstrap install --tools go --source-policy mainland-china --yes

# Resolve a conflict without changing locale settings.
go run ./cmd/bootstrap plan --tools go --source-policy global
```

On Windows the registry locale is the operating-system signal. On other platforms you can observe locale effects with `LANG` or `LC_ALL`, and time-zone effects with `TZ`. For example, in PowerShell:

```powershell
$env:TZ = "Asia/Shanghai"
go run ./cmd/bootstrap plan --tools go
```

Package managers continue to use their own configured repositories. The source policy does not change them, and DX does not independently verify their configured sources.
