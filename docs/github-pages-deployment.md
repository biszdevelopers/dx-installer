# GitHub Pages deployment

GitHub Pages is the zero-cost secondary distribution channel for DX. The release workflow publishes the same signed release to Pages and to the VPS, so both advertised URLs work with one set of launchers.

## URLs

For the `biszdevelopers/dx-installer` repository the project site is:

```text
https://biszdevelopers.github.io/dx-installer/
```

The stable entry points are:

```text
https://biszdevelopers.github.io/dx-installer/install.sh
https://biszdevelopers.github.io/dx-installer/install.ps1
```

Versioned files live below `releases/vX.Y.Z/`, matching the layout used by the VPS. The origin embedded in the launchers includes the `/dx-installer` path prefix, so the download URL is `https://biszdevelopers.github.io/dx-installer/releases/vX.Y.Z/<artifact>`.

## One-time repository setup

1. Open **Settings → Pages**.
2. Under **Build and deployment**, set **Source** to **GitHub Actions**.
3. Confirm that Actions are allowed for the repository. The workflow requests `pages: write` and `id-token: write` only in the Pages job.
4. The `github-pages` environment is created automatically on the first deployment. Releases are dispatched from tags, so its deployment branch policies must allow the release tags (a `v*` tag policy; the default `main` branch policy alone is not enough). Add protection rules there if you want manual approval in addition to the `production` environment used by the signing job.

No custom domain, paid plan, secret, or external account is required. A custom domain is optional and free, but changing it changes the origin embedded in the launchers, so rebuild the release after configuring it.

If `DX_SIGNING_PRIVATE_KEY` is configured, the release is signed with that persistent key. Otherwise the workflow generates an ephemeral Ed25519 key on the runner. Both are internally consistent because the released binary pins the matching public key at build time, but only a persistent key gives releases a stable identity across versions.

## Workflow behavior

The `Release` workflow runs `build` first, which signs the release once and uploads it as a workflow artifact. The `pages` job then:

1. Downloads the signed release artifact.
2. Builds a static site containing `install.sh`, `install.ps1`, `.nojekyll`, and `releases/vX.Y.Z/`.
3. Uploads the site with `actions/upload-pages-artifact`.
4. Deploys it with `actions/deploy-pages`.
5. Runs `deployment/scripts/check-pages-release.sh` against the deployed URL. The check retries while Pages propagates, then verifies both launchers, the signed metadata, and each published artifact.

Each deployment publishes only the current release. Older versioned directories are replaced rather than accumulated, which keeps the site well below the 1 GB Pages limit. The VPS remains the versioned archive for pinned URLs. GitHub's published limits for Pages are 1 GB per site and 100 GB per month of soft bandwidth; DX's binaries are a few tens of megabytes per release, so a normal release is far below both. If you need to retain many pinned versions on Pages, add explicit pruning rather than letting the site grow without bound.

## Failure modes

- **Pages unavailable on the network:** use the VPS origin or run a saved copy of the launcher locally. See [regional support](regional-support.md).
- **404 after deployment:** Pages can take a minute or two to propagate. The check script retries for several minutes before failing.
- **Deployment rejected:** verify that Pages is enabled with the GitHub Actions source and that the repository allows the `pages` and `id-token` permissions.
- **Enablement step fails:** enable Pages manually with the steps above, then re-run the workflow.
