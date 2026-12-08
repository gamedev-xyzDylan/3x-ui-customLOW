#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
export PATH="/opt/3x-ui-verify/bin:/usr/local/bin:/usr/bin:/bin"
export CGO_ENABLED=1 GOTOOLCHAIN=local
export HUSKY=0
for tool in git go gcc node npm make golangci-lint; do
    if ! command -v "$tool" >/dev/null; then
        printf 'Missing %s in the WSL verification environment. See docs/development/testing.md.\n' "$tool" >&2
        exit 1
    fi
done

cache="${XDG_CACHE_HOME:-$HOME/.cache}/3x-ui-verify"
mkdir -p -- "$cache"
export PLAYWRIGHT_BROWSERS_PATH="$cache/playwright"
snapshot=$(mktemp -d "$cache/source.XXXXXXXX")
trap 'rm -rf -- "$snapshot"' EXIT

cd -- "$repo"
# Include local changes while leaving the Windows Git index, build output and data in place.
git -c "safe.directory=$repo" ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' path; do
        if [[ -f $path || -L $path ]]; then
            printf '%s\0' "$path"
        fi
    done |
    tar -cf - --null --verbatim-files-from -T - |
    tar -xf - -C "$snapshot"

cd -- "$snapshot"
git init -q
git add -- frontend/src/generated frontend/public/openapi.json
npm ci --prefix frontend --prefer-offline
(cd frontend && npx playwright install --only-shell chromium)

if (( $# == 0 )); then
    set -- verify
fi
make "$@"
