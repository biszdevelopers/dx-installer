# Pull request

## Summary

Describe what changed and why.

## Related issues

Link issues with `Closes #123` when appropriate.

## Testing

Describe how the change was tested and on which platform.

- [ ] `go test ./...` passes
- [ ] `go vet ./...` passes
- [ ] `go run ./cmd/catalog-check` passes when the catalog changed
- [ ] New or updated tests cover the behavior change
- [ ] Platform claims are backed by an actual run, not only cross-compilation
- [ ] Documentation is updated when behavior, flags, or requirements changed

## Checklist

- [ ] Commits use scoped Conventional Commit messages
- [ ] No secrets, credentials, or personal data are included
- [ ] The change keeps DX an installer rather than a package manager or platform
