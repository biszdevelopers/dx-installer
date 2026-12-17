# GitHub Pages deployment

GitHub Pages is the active, zero-cost distribution channel for DX. It hosts the documentation site and the signed installer release together, as one static site. There is no server, database, account system, or paid host in this channel.

## URLs and site layout

For the `biszdevelopers/dx-installer` repository the project site is:

```text
https://biszdevelopers.github.io/dx-installer/
```

The stable entry points are:

```text
https://biszdevelopers.github.io/dx-installer/install.sh
https://biszdevelopers.github.io/dx-installer/install.ps1
```

Versioned files live below `releases/vX.Y.Z/`:

```text
https://biszdevelopers.github.io/dx-installer/releases/v1.2.3/
https://biszdevelopers.github.io/dx-installer/releases/v1.2.3/dx-bootstrap-linux-amd64
https://biszdevelopers.github.io/dx-installer/releases/v1.2.3/SHA256SUMS
https://biszdevelopers.github.io/dx-installer/releases/v1.2.3/SHA256SUMS.sig
https://biszdevelopers.github.io/dx-installer/releases/v1.2.3/SHA256SUMS.pub
https://biszdevelopers.github.io/dx-installer/releases/v1.2.3/RELEASE
https://biszdevelopers.github.io/dx-installer/releases/v1.2.3/install.sh
https://biszdevelopers.github.io/dx-installer/releases/v1.2.3/install.ps1
```

The origin embedded in the launchers includes the `/dx-installer` path prefix, so the launcher's download URL is:

```text
https://biszdevelopers.github.io/dx-installer/releases/vX.Y.Z/<bootstrap artifact>
```

The deployed site is assembled from two sources:

```text
<site root>/
  .nojekyll
  index.html                  # VitePress home
  <VitePress pages and assets> # built from docs/ with base /dx-installer/
  install.sh                  # copy of the current release launcher
  install.ps1                 # copy of the current release launcher
  releases/
    vX.Y.Z/
      dx-bootstrap-*.exe
      dx-bootstrap-*
      install.sh
      install.ps1
      RELEASE
      SHA256SUMS
      SHA256SUMS.sig
      SHA256SUMS.pub
```

`.nojekyll` disables Jekyll processing so files and directories that start with an underscore are served as-is.

The VitePress `base` is `/dx-installer/`, set in `docs/.vitepress/config.mts`. It must match the URL path of the site. Serving the same build at a custom-domain root without changing `base` breaks asset URLs. If the site path changes, update `base` and the `--origin` passed to `cmd/release` together, then rebuild the release.

## Docs and installer share one Pages site

This is the important operational fact:

- The `Documentation site` workflow (`.github/workflows/docs.yml`) builds the docs and uploads `dx-docs-site` as an artifact. It does **not** deploy to Pages.
- The `Release` workflow (`.github/workflows/release.yml`) builds the docs again, merges them with the release directory, and deploys the combined site.

So a documentation change reaches the public site only when a release is deployed. The docs workflow gives pull requests and `main` a build check, not a publication mechanism.

Because the deployment replaces the whole site, a release also replaces the docs with the docs built from the release tag. An old release re-run therefore restores old documentation too.

## One-time repository setup

1. Open **Settings → Pages**.
2. Under **Build and deployment**, set **Source** to **GitHub Actions**.
3. Confirm that Actions are allowed for the repository. The workflow declares `pages: write` and `id-token: write` only in the `pages` job.
4. On first deployment GitHub creates the `github-pages` environment. Because releases are dispatched from tags, its deployment branch policies must allow release tags (a `v*` tag policy; a `main`-only policy is not enough). Add protection rules there if you want manual approval.
5. Optionally configure a custom domain. It is free but changes the origin embedded in the launchers, so rebuild and republish after changing it.

No secret, paid plan, deploy key, or external account is required. `actions/configure-pages` is called with `enablement: true` and `GITHUB_TOKEN`, so the workflow attempts to enable Pages if it is not already enabled; the repository setting remains the durable configuration.

## What the release workflow does

The `Release` workflow is manual and takes a `version` input. It only runs from the matching tag. The relevant jobs are:

### `build`

Runs on `ubuntu-24.04` after the six-platform `verify` matrix and the package-manager integration workflow succeed. It signs the release once with `go run ./cmd/release`, using:

```text
--origin https://biszdevelopers.github.io/dx-installer
--output-dir $RUNNER_TEMP/dx-distribution
```

and uploads `dx-release` with 7-day retention. See [Release process](release-process.md) for key handling.

### `pages`

Runs on `ubuntu-24.04` with a 20-minute timeout and these job permissions:

```yaml
contents: read
pages: write
id-token: write
```

It uses the `github-pages` environment, whose URL is the deployment output. Steps:

1. Check out the tag.
2. Set up pnpm `12.14.0` and Node `24` with the dependency cache keyed by `docs/pnpm-lock.yaml`.
3. `pnpm install --frozen-lockfile` in `docs/`.
4. `pnpm docs:build` in `docs/`.
5. Download the `dx-release` artifact.
6. Assemble the site: copy `docs/.vitepress/dist/.`, copy the release directory to `releases/<version>/`, copy `install.sh` and `install.ps1` to the site root, and create `.nojekyll`.
7. Call `actions/configure-pages` with enablement.
8. Upload with `actions/upload-pages-artifact`.
9. Deploy with `actions/deploy-pages`.
10. Run `deployment/scripts/check-pages-release.sh <page URL> <version>`.

The release artifact contains only the signed release directory. The temporary private key is written outside that directory and deleted with `if: always()`, so it is never uploaded.

## What the post-deploy check verifies

`check-pages-release.sh` takes the HTTPS origin and version. It validates the origin character set and the version pattern, then:

1. Polls `HEAD <origin>/install.sh` up to 20 times with 15 seconds between attempts (each probe has a 20 second connect timeout and 30 second total timeout). This waits for Pages propagation.
2. Downloads `install.sh`, `install.ps1`, and `releases/<version>/{RELEASE,SHA256SUMS,SHA256SUMS.sig,SHA256SUMS.pub,install.sh,install.ps1}` with curl retries.
3. Requires `RELEASE` to contain exactly `version=<version>`.
4. Requires the origin string to appear in both the root `install.sh` and `install.ps1`.
5. For every `target=` line in `RELEASE`, HEAD-checks that the corresponding bootstrap artifact exists.

It does **not** verify the Ed25519 signature, compare the public key, or download and hash the bootstrap binaries. Those checks exist in `verify-release` on the client and in the VPS publish script, not in this smoke test. A passing check means the site is reachable and structurally consistent, not that the release is cryptographically valid.

## Limits

GitHub's published limits for Pages:

| Limit | Value |
| --- | --- |
| Published site size | 1 GB |
| Bandwidth (soft) | 100 GB per month |

DX's release is a few tens of megabytes, and the docs are small, so a normal deployment is far below both. Each deployment publishes only the current release: older `releases/` directories are replaced, not accumulated. If you need to retain many pinned versions on Pages, add explicit pruning and a size check rather than letting the site grow without bound.

Other practical bounds:

- The `dx-release` workflow artifact is retained for 7 days.
- The `pages` job times out after 20 minutes.
- The post-deploy check can spend roughly 5 minutes waiting for propagation, plus download time.
- The `dx-production-release` concurrency group serializes release runs; a second run waits rather than cancels the first.

## Failure modes

| Symptom | Likely cause | What to do |
| --- | --- | --- |
| Docs build fails | Broken Markdown/VitePress config, or pnpm lockfile drift | Run `pnpm install --frozen-lockfile` and `pnpm docs:build` in `docs/` locally |
| `cp: ... install.sh: No such file` during assembly | The release was generated without a Unix target (or without a Windows target for `install.ps1`) | Regenerate with the full matrix, or adjust the assembly step deliberately |
| Deployment rejected or stuck | `github-pages` environment does not allow the tag ref, or required reviewers have not approved | Add a `v*` tag policy and approve the deployment |
| `configure-pages` fails | Pages is not enabled or the token lacks permission | Enable Pages manually with the Actions source, then re-run |
| 404 after deployment | Pages is still propagating | Wait; the check retries for several minutes |
| Check fails on the origin string | The release was built with a different origin (for example after a custom-domain change) | Rebuild the release with the current origin |
| Check fails on a missing artifact | The target list in `RELEASE` and the uploaded files disagree | Inspect the release directory before deploying |
| Pages unavailable on the network | Outage or blocked network | Run a saved copy of the launcher locally; see [regional support](regional-support.md) and [offline installation](offline-installation.md) |
| Site exceeds limits | Accumulated releases or oversized assets | Prune old release directories and rebuild |

## Rollback

Pages keeps no version history of its own. Every deployment replaces the site.

- **Redeploy an earlier release:** re-run its `Release` workflow run while the `dx-release` artifact is retained (7 days), or rebuild it from the matching tag and dispatch again.
- **Consequence:** an old deployment also replaces the documentation with the docs from that tag.
- **Signing identity:** rebuilding from a tag with an ephemeral key produces different binaries (different pinned key and signature) than the original artifact. Only a persistent `DX_SIGNING_PRIVATE_KEY` reproduces a stable identity.
- **No partial rollback:** the whole site is replaced, including docs and `install.sh` / `install.ps1`.

The optional VPS channel has a real rollback (`deployment/scripts/rollback-release.sh`), because it keeps versioned directories and switches a `current` symlink. It is not part of the release workflow.

## Working on the docs locally

The docs use VitePress with pnpm. From `docs/`:

```powershell
pnpm install --frozen-lockfile
pnpm docs:dev      # local dev server
pnpm docs:build    # production build into .vitepress/dist
pnpm docs:preview  # preview the production build
```

`package.json` declares Node `>=20`; the workflow uses Node 24 and pnpm 12.14.0. Do not commit `docs/node_modules` or `docs/.vitepress/dist`.

## Security notes for this channel

- Everything uploaded to Pages is public, including `SHA256SUMS.pub`. That is intentional: it is a public verification key.
- The private signing key is never part of the site artifact. It is removed before upload even on failure.
- The docs site has no dynamic endpoints and receives no installation data. DX sends nothing to the host.
- Pages serves content over HTTPS. DX does not control GitHub's cache headers for this channel; the no-store header check applies only to the optional Caddy-based VPS deployment.
- The launchers are only as trustworthy as the Pages account and TLS path. See [Security model](security.md).

## Related pages

- [Release process](release-process.md) for signing, the artifact matrix, and the workflow jobs.
- [Security model](security.md) for trust boundaries.
- [Quick start](quick-start.md) for using the hosted launchers.
- [Troubleshooting](troubleshooting.md) for install and environment issues.
