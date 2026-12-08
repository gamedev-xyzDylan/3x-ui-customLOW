#!/usr/bin/env bash
# Run the release lifecycle in a disposable Ubuntu container without network access.
set -euo pipefail

repo=$(cd -- "$(dirname -- "$0")/../.." && pwd)
if [[ "${1:-}" != --inside-container ]]; then
    exec docker run --rm --network none -v "$repo:/source:ro" "${SMOKE_IMAGE:-ubuntu:24.04}" \
        bash /source/deploy/test/custom-release.sh --inside-container
fi
[[ -f /.dockerenv && "$repo" == /source ]] || exit 1

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
export FIXTURES="$work/releases" REQUESTS="$work/requests" MUTATIONS="$work/mutations"
export XUI_MAIN_FOLDER="$work/panel" XUI_SERVICE="$work/systemd" XUI_NONINTERACTIVE=1
export XUI_UPDATE_STATUS_FILE="$work/update-status.json" XUI_UPDATE_RUN_ID=4301
mkdir -p "$work/bin" "$FIXTURES" "$XUI_SERVICE"
: > "$REQUESTS"
: > "$MUTATIONS"
export PATH="$work/bin:$PATH"

for command in apt-get systemctl pkill; do
    cat > "$work/bin/$command" <<'EOF'
#!/usr/bin/env bash
printf '%s %s\n' "${0##*/}" "$*" >> "$MUTATIONS"
if [[ "${0##*/}" == systemctl && "${1:-}" == --version ]]; then
    echo 'systemd 255'
fi
EOF
    chmod +x "$work/bin/$command"
done

cat > "$work/bin/curl" <<'EOF'
#!/usr/bin/env bash
set -eu
output=
while (($#)); do
    case "$1" in
        --output) output=$2; shift ;;
        https://*) url=$1 ;;
    esac
    shift
done
printf '%s\n' "$url" >> "$REQUESTS"
case "$url" in
    https://api.github.com/repos/custom-owner/panel/releases/latest)
        printf '{"tag_name":"v90.1.0"}\n' > "$output"
        printf '200' ;;
    https://github.com/custom-owner/panel/releases/download/*)
        cp "$FIXTURES/${url#*/releases/download/}" "$output" || exit 22 ;;
    https://api4.ipify.org)
        printf '192.0.2.10\n200' ;;
    *) exit 22 ;;
esac
EOF
chmod +x "$work/bin/curl"

case $(uname -m) in
    x86_64) architecture=amd64 ;;
    aarch64) architecture=arm64 ;;
    *) echo 'Smoke test requires amd64 or arm64.' >&2; exit 1 ;;
esac
asset="x-ui-linux-$architecture.tar.gz"

make_fixture() {
    local tag="$1" marker_repository="$2"
    local root="$work/build/$tag"
    mkdir -p "$root/x-ui/bin" "$FIXTURES/$tag"
    cp /source/{install.sh,update.sh,release-source.sh,x-ui.sh,x-ui.rc,x-ui.service.debian,x-ui.service.arch,x-ui.service.rhel} "$root/x-ui/"
    printf '3x-ui-custom\n%s\n%s\n' "$marker_repository" "$tag" > "$root/x-ui/custom-release"
    cat > "$root/x-ui/x-ui" <<EOF
#!/usr/bin/env bash
case "\$*" in
    -v) echo '${tag#v}' ;;
    'setting -show true') printf 'hasDefaultCredential: false\nport: 32053\nwebBasePath: /smoke/\n' ;;
esac
EOF
    printf 'xray fixture\n' > "$root/x-ui/bin/xray-linux-$architecture"
    tar -czf "$FIXTURES/$tag/$asset" -C "$root" x-ui
    (cd "$FIXTURES/$tag" && sha256sum "$asset" > "$asset.sha256")
}

expect_stop() {
    local label="$1"
    shift
    : > "$MUTATIONS"
    if "$@" > "$work/failure.log" 2>&1; then
        echo "Unexpected success: $label" >&2
        cat "$work/failure.log" >&2
        exit 1
    fi
    if [[ -s "$MUTATIONS" ]]; then
        echo "Unexpected service or package-manager action: $label" >&2
        cat "$MUTATIONS" >&2
        exit 1
    fi
    echo "PASS: $label"
}

unset XUI_RELEASE_REPOSITORY
expect_stop 'no source stops first install before network or service changes' bash /source/install.sh
expect_stop 'upstream is rejected case-insensitively' env XUI_RELEASE_REPOSITORY=MHSanaei/3X-UI bash /source/install.sh
[[ ! -s "$REQUESTS" && ! -e "$XUI_MAIN_FOLDER" ]]

make_fixture v90.1.0 custom-owner/panel
make_fixture dev-latest custom-owner/panel
make_fixture v90.2.0 mhsanaei/3x-ui
make_fixture v90.3.0 custom-owner/panel
printf '0%.0s' {1..64} > "$FIXTURES/v90.3.0/$asset.sha256"
printf '\n' >> "$FIXTURES/v90.3.0/$asset.sha256"
make_fixture v90.4.0 custom-owner/panel
rm "$FIXTURES/v90.4.0/$asset"

env XUI_RELEASE_REPOSITORY=Custom-Owner/Panel bash /source/install.sh > "$work/install.log" 2>&1 || {
    cat "$work/install.log" >&2
    exit 1
}
grep -qx 'XUI_RELEASE_REPOSITORY=custom-owner/panel' /etc/default/x-ui
grep -qx 'systemctl restart x-ui' "$MUTATIONS"
[[ $("$XUI_MAIN_FOLDER/x-ui" -v) == 90.1.0 ]]
echo 'PASS: stable custom package installs and persists its source'
printf 'custom fixture\n' > "$XUI_MAIN_FOLDER/bin/custom.dat"
mkdir -p /etc/x-ui
printf 'database fixture\n' > /etc/x-ui/x-ui.db

expect_stop 'missing checksum stops an update' bash "$XUI_MAIN_FOLDER/update.sh" v90.9.0
expect_stop 'missing archive stops an update' bash "$XUI_MAIN_FOLDER/update.sh" v90.4.0
expect_stop 'checksum mismatch stops an update' bash "$XUI_MAIN_FOLDER/update.sh" v90.3.0
expect_stop 'valid checksum with a different release identity stops an update' bash "$XUI_MAIN_FOLDER/update.sh" v90.2.0
grep -q '"state":"failed"' "$XUI_UPDATE_STATUS_FILE"
[[ $("$XUI_MAIN_FOLDER/x-ui" -v) == 90.1.0 ]]

bash "$XUI_MAIN_FOLDER/update.sh" dev-latest > "$work/update.log" 2>&1 || {
    cat "$work/update.log" >&2
    exit 1
}
[[ $("$XUI_MAIN_FOLDER/x-ui" -v) == dev-latest ]]
grep -qx 'custom fixture' "$XUI_MAIN_FOLDER/bin/custom.dat"
grep -qx 'database fixture' /etc/x-ui/x-ui.db
grep -q '"state":"success"' "$XUI_UPDATE_STATUS_FILE"
grep -qx 'systemctl start x-ui' "$MUTATIONS"
! grep -i 'mhsanaei\|raw.githubusercontent.com' "$REQUESTS"
echo 'PASS: the installed updater uses the saved source and preserves the database and custom files'
