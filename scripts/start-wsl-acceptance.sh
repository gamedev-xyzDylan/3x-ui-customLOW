#!/usr/bin/env bash
set -euo pipefail
umask 077

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
version=$(<"$repo/internal/config/version")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail 'Invalid acceptance package version.'
[[ $(uname -m) == x86_64 ]] || fail 'This acceptance package requires Linux amd64.'
for tool in python3 curl ss flock; do
    command -v "$tool" >/dev/null || fail "Ubuntu is missing $tool."
done

base="${1:-$HOME/.local/share/3x-ui-customlow/acceptance}"
mkdir -p -- "$base/data" "$base/log"
base=$(cd -- "$base" && pwd -P)
app="$base/v$version/x-ui"
export XUI_DB_TYPE=sqlite XUI_DB_FOLDER="$base/data" XUI_LOG_FOLDER="$base/log"
export XUI_BIN_FOLDER="$app/bin" XUI_ENABLE_FAIL2BAN=false
database="$XUI_DB_FOLDER/x-ui.db"
program_stage= db_stage= app_pid=

cleanup() {
    if [[ -n "$app_pid" ]]; then
        kill -TERM "$app_pid" 2>/dev/null || true
        wait "$app_pid" 2>/dev/null || true
    fi
    [[ -z "$program_stage" ]] || rm -rf -- "$program_stage"
    [[ -z "$db_stage" ]] || rm -rf -- "$db_stage"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

read_listeners() {
    python3 - "$1" "${2:-}" <<'PY'
from contextlib import closing, ExitStack
from pathlib import Path
import socket
import sqlite3
import sys
from urllib.parse import quote

keys = ('webListen', 'webPort', 'webBasePath', 'webCertFile', 'webKeyFile',
        'subEnable', 'subListen', 'subPort')
try:
    with closing(sqlite3.connect(Path(sys.argv[1]).as_uri() + '?mode=ro', uri=True)) as db:
        bindings = ','.join('?' for _ in keys)
        settings = dict(db.execute(f'SELECT key, value FROM settings WHERE key IN ({bindings}) ORDER BY id', keys))

    panel_port = int(settings.get('webPort', '2053'))
    ports = [panel_port]
    if settings.get('webListen') != '127.0.0.1':
        sys.exit('The acceptance panel must listen on 127.0.0.1.')
    if settings.get('subEnable', 'true').lower() not in ('false', 'f', '0'):
        if settings.get('subListen') != '127.0.0.1':
            sys.exit('The acceptance subscription listener must use 127.0.0.1.')
        ports.append(int(settings.get('subPort', '2096')))
    if len(set(ports)) != len(ports) or any(not 1 <= port <= 65535 for port in ports):
        sys.exit('Acceptance listeners must use valid, distinct ports.')

    if sys.argv[2] == 'check-ports':
        with ExitStack() as sockets:
            for port in ports:
                listener = sockets.enter_context(socket.socket())
                listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
                try:
                    listener.bind(('127.0.0.1', port))
                except OSError:
                    sys.exit(f'Ubuntu port {port} is in use. Stop the process using it and try again.')

    path = '/' + settings.get('webBasePath', '/').strip().strip('/')
    if not path.endswith('/'):
        path += '/'
    scheme = 'https' if settings.get('webCertFile') and settings.get('webKeyFile') else 'http'
    print(f'{panel_port} {scheme}://127.0.0.1:{panel_port}{quote(path)}')
except (OSError, sqlite3.Error, ValueError) as exc:
    sys.exit(f'Could not read the acceptance listener settings: {exc}')
PY
}

find_running_panel() {
    local pid
    while IFS= read -r pid; do
        if [[ $(readlink -f "/proc/$pid/exe" 2>/dev/null) == "$app/x-ui" ]] &&
            grep -Fzxq -- "XUI_DB_FOLDER=$XUI_DB_FOLDER" "/proc/$pid/environ" 2>/dev/null; then
            printf '%s\n' "$pid"
            return 0
        fi
    done < <(ss -Hltnp "src 127.0.0.1 and sport = :$1" | grep -oE 'pid=[0-9]+' | cut -d= -f2)
    return 1
}

wait_for_panel() {
    local pid="$1" url="$2" status deadline=$((SECONDS + 45))
    while (( SECONDS < deadline )); do
        kill -0 "$pid" 2>/dev/null || return 1
        status=$(curl --noproxy '*' --insecure --silent --max-time 1 --output /dev/null \
            --write-out '%{http_code}' "$url") || true
        if [[ "$status" == 200 ]] && kill -0 "$pid" 2>/dev/null; then
            printf 'XUI_WSL_ACCEPTANCE_READY %s\n' "$url"
            return 0
        fi
        sleep .25
    done
    return 1
}

if [[ -f "$database" && -x "$app/x-ui" ]]; then
    listeners=$(read_listeners "$database")
    read -r panel_port panel_url <<< "$listeners"
    if running_pid=$(find_running_panel "$panel_port"); then
        printf 'The WSL acceptance panel is already running. Use its original terminal to stop it.\n'
        wait_for_panel "$running_pid" "$panel_url" || fail 'The existing WSL panel did not become ready.'
        exit 0
    fi
fi

exec 9>"$base/launcher.lock"
flock -n 9 || fail 'The WSL acceptance panel is starting in another window.'

if [[ ! -x "$app/x-ui" || ! -x "$app/bin/xray-linux-amd64" ]]; then
    bundle="$repo/.cache/custom-release-v$version"
    asset=x-ui-linux-amd64.tar.gz
    [[ -f "$bundle/$asset" && -f "$bundle/$asset.sha256" ]] ||
        fail "Missing the Linux acceptance package or its SHA-256 file in $bundle."
    read -r expected_hash _ < "$bundle/$asset.sha256"
    actual_hash=$(sha256sum "$bundle/$asset")
    [[ "$expected_hash" =~ ^[[:xdigit:]]{64}$ && "${actual_hash%% *}" == "${expected_hash,,}" ]] ||
        fail 'The Linux acceptance package failed SHA-256 verification.'
    program_stage=$(mktemp -d "$base/.program.XXXXXXXX")
    tar --no-same-owner -xzf "$bundle/$asset" -C "$program_stage"
    [[ -x "$program_stage/x-ui/x-ui" && -x "$program_stage/x-ui/bin/xray-linux-amd64" ]] ||
        fail 'The Linux acceptance package is missing an executable.'
    mkdir -p -- "${app%/x-ui}"
    [[ ! -e "$app" ]] || fail "The existing program at $app is incomplete. Move that program folder aside and retry."
    mv -T -- "$program_stage/x-ui" "$app"
fi

cd -- "$app"
[[ $(./x-ui -v) == "$version" ]] || fail 'The extracted panel version does not match the project version.'

if [[ ! -e "$database" ]]; then
    panel_port=${XUI_WSL_ACCEPTANCE_PANEL_PORT:-32153}
    sub_port=${XUI_WSL_ACCEPTANCE_SUB_PORT:-32997}
    password=$(</proc/sys/kernel/random/uuid)
    db_stage=$(mktemp -d "$base/.database.XXXXXXXX")
    output=$(XUI_DB_FOLDER="$db_stage" ./x-ui setting -listenIP 127.0.0.1 -port "$panel_port" \
        -webBasePath /acceptance-wsl/ -username wsl-acceptance -password "$password")
    grep -Fxq 'Username and password updated successfully' <<< "$output" || fail 'Could not create the acceptance user.'
    python3 - "$db_stage/x-ui.db" "$sub_port" <<'PY'
import sqlite3
import sys

with sqlite3.connect(sys.argv[1]) as db:
    for key, value in {'subListen': '127.0.0.1', 'subPort': sys.argv[2]}.items():
        if db.execute('UPDATE settings SET value=? WHERE key=?', (value, key)).rowcount == 0:
            db.execute('INSERT INTO settings (key, value) VALUES (?, ?)', (key, value))
PY
    listeners=$(read_listeners "$db_stage/x-ui.db" check-ports)
    ln -- "$db_stage/x-ui.db" "$database" || fail 'The acceptance database was created by another launcher. Retry.'
    printf 'First login: wsl-acceptance\nPassword (shown once): %s\n' "$password"
    unset password output
else
    listeners=$(read_listeners "$database" check-ports)
fi
read -r panel_port panel_url <<< "$listeners"
export XUI_PORT="$panel_port"
printf 'Starting 3x-ui %s in Ubuntu. Press Ctrl+C to stop the panel.\n' "$version"
./x-ui &
app_pid=$!
wait_for_panel "$app_pid" "$panel_url" || fail 'The WSL acceptance panel did not become ready.'
wait "$app_pid"
app_pid=
