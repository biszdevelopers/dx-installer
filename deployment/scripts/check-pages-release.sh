#!/bin/sh
set -eu

if [ "$#" -ne 2 ]; then
    printf 'Usage: %s HTTPS_ORIGIN VERSION\n' "$0" >&2
    exit 2
fi
origin=${1%/}
version=$2
case "$origin" in https://*) ;; *) printf 'Origin must use HTTPS.\n' >&2; exit 2 ;; esac
case "$origin" in *[!A-Za-z0-9.:/_-]*) printf 'Origin contains unsupported characters.\n' >&2; exit 2 ;; esac
printf '%s\n' "$version" | grep -Eq '^v(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$' || {
    printf 'Invalid release version.\n' >&2
    exit 2
}
command -v curl >/dev/null 2>&1 || { printf 'curl is required.\n' >&2; exit 1; }

temporary_directory=$(mktemp -d "${TMPDIR:-/tmp}/dx-pages-check.XXXXXXXX")
cleanup() {
    result=$?
    trap - EXIT HUP INT TERM
    rm -rf "$temporary_directory" || { printf 'Could not remove smoke-test files.\n' >&2; [ "$result" -ne 0 ] || result=1; }
    exit "$result"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

fetch() {
    curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 \
        --connect-timeout 20 --max-time 120 --retry 8 --retry-delay 15 --retry-all-errors \
        "$1" --output "$2"
}

check_exists() {
    curl --fail --silent --show-error --location --head --proto '=https' --tlsv1.2 \
        --connect-timeout 20 --max-time 60 --retry 8 --retry-delay 15 --retry-all-errors \
        "$1" --output /dev/null
}

# Single probe for the propagation wait loop: the loop itself is the retry
# mechanism, so curl must not multiply it (20 attempts x 8 retries x 15s would
# exceed the job timeout).
wait_for_entry() {
    curl --fail --silent --show-error --location --head --proto '=https' --tlsv1.2 \
        --connect-timeout 20 --max-time 30 \
        "$1" --output /dev/null
}

# Pages deployments can take a short while to become visible after the API reports success.
attempt=0
while [ "$attempt" -lt 20 ]; do
    if wait_for_entry "$origin/install.sh" 2>/dev/null; then
        break
    fi
    attempt=$((attempt + 1))
    if [ "$attempt" -lt 20 ]; then
        sleep 15
    fi
done
[ "$attempt" -lt 20 ] || { printf 'GitHub Pages entry point was not reachable: %s/install.sh\n' "$origin" >&2; exit 1; }

fetch "$origin/install.sh" "$temporary_directory/install.sh"
fetch "$origin/install.ps1" "$temporary_directory/install.ps1"
fetch "$origin/releases/$version/RELEASE" "$temporary_directory/RELEASE"
fetch "$origin/releases/$version/SHA256SUMS" "$temporary_directory/SHA256SUMS"
fetch "$origin/releases/$version/SHA256SUMS.sig" "$temporary_directory/SHA256SUMS.sig"
fetch "$origin/releases/$version/SHA256SUMS.pub" "$temporary_directory/SHA256SUMS.pub"
fetch "$origin/releases/$version/install.sh" "$temporary_directory/release-install.sh"
fetch "$origin/releases/$version/install.ps1" "$temporary_directory/release-install.ps1"

grep -Fqx "version=$version" "$temporary_directory/RELEASE" || {
    printf 'Published Pages release metadata has the wrong version.\n' >&2
    exit 1
}
grep -Fq "$origin" "$temporary_directory/install.sh" || {
    printf 'Published Pages install.sh does not reference %s as a download source.\n' "$origin" >&2
    exit 1
}
grep -Fq "$origin" "$temporary_directory/install.ps1" || {
    printf 'Published Pages install.ps1 does not reference %s as a download source.\n' "$origin" >&2
    exit 1
}
while IFS='=' read -r key target; do
    [ "$key" = target ] || continue
    platform=${target%%/*}
    architecture=${target#*/}
    case "$platform-$architecture" in
        windows-amd64|windows-arm64) artifact="dx-bootstrap-$platform-$architecture.exe" ;;
        macos-amd64|macos-arm64|linux-amd64|linux-arm64|freebsd-amd64) artifact="dx-bootstrap-$platform-$architecture" ;;
        *) printf 'Unexpected target in published metadata: %s\n' "$target" >&2; exit 1 ;;
    esac
    check_exists "$origin/releases/$version/$artifact"
done < "$temporary_directory/RELEASE"

printf 'Published GitHub Pages release endpoints verified for %s at %s.\n' "$version" "$origin"
