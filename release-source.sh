#!/usr/bin/env bash
# Shared Linux install and update release policy. Source this file from Bash.

xui_require_release_repository() {
    local repository="${XUI_RELEASE_REPOSITORY:-}"
    repository="${repository,,}"
    if [[ ! "$repository" =~ ^[a-z0-9][a-z0-9-]*/[a-z0-9_.-]+$ ||
        "${repository#*/}" == "." || "${repository#*/}" == ".." ||
        "$repository" == "mhsanaei/3x-ui" ]]; then
        echo 'Set XUI_RELEASE_REPOSITORY to the custom GitHub release repository (owner/repo).' >&2
        return 1
    fi
    export XUI_RELEASE_REPOSITORY="$repository"
}

xui_release_curl() {
    local options=(--fail --silent --show-error --retry 3 --connect-timeout 15
        --proto '=https' --proto-redir '=https')
    if [[ -n "${XUI_UPDATE_PROXY:-}" ]]; then
        options+=(--proxy "$XUI_UPDATE_PROXY")
    fi
    curl "${options[@]}" "$@"
}

# Populate a private staging directory before touching the installed panel.
xui_prepare_release() {
    local tag="$1" architecture="$2" stage="$3"
    local repository="$XUI_RELEASE_REPOSITORY" asset url status checksum actual file
    if [[ -z "$tag" ]]; then
        status=$(xui_release_curl --max-time 60 --output "$stage/latest.json" --write-out '%{http_code}' \
            "https://api.github.com/repos/$repository/releases/latest") || return 1
        if [[ "$status" != 200 ]]; then
            echo "Custom release lookup for $repository returned HTTP $status." >&2
            return 1
        fi
        tag=$(sed -nE 's/.*"tag_name"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' "$stage/latest.json")
        if [[ "$tag" == "dev-latest" ]]; then
            echo "No stable custom release found in $repository." >&2
            return 1
        fi
    fi
    if [[ "$tag" != "dev-latest" && ! "$tag" =~ ^v[0-9]+\.[0-9]+\.[0-9]+([-+][A-Za-z0-9.+-]+)?$ ]]; then
        echo "Invalid or missing custom release tag: $tag" >&2
        return 1
    fi

    asset="x-ui-linux-$architecture.tar.gz"
    url="https://github.com/$repository/releases/download/$tag/$asset"
    xui_release_curl --location --max-time 60 --output "$stage/$asset.sha256" "$url.sha256" || return 1
    read -r checksum _ < "$stage/$asset.sha256"
    if [[ ! "$checksum" =~ ^[[:xdigit:]]{64}$ ]]; then
        echo "Invalid SHA-256 file for $repository $tag ($architecture)." >&2
        return 1
    fi
    xui_release_curl --location --speed-limit 1 --speed-time 300 --output "$stage/$asset" "$url" || return 1
    actual=$(sha256sum "$stage/$asset") || return 1
    if [[ "${actual%% *}" != "${checksum,,}" ]]; then
        echo "SHA-256 mismatch for $repository $tag ($architecture)." >&2
        return 1
    fi

    tar --no-same-owner -xzf "$stage/$asset" -C "$stage" || return 1
    for file in custom-release x-ui x-ui.sh install.sh update.sh release-source.sh x-ui.rc \
        x-ui.service.debian x-ui.service.arch x-ui.service.rhel "bin/xray-linux-$architecture"; do
        if [[ ! -f "$stage/x-ui/$file" || ! -s "$stage/x-ui/$file" || -L "$stage/x-ui/$file" ]]; then
            echo "Custom release $repository $tag is missing a regular $file file." >&2
            return 1
        fi
    done
    if ! printf '3x-ui-custom\n%s\n%s\n' "$repository" "$tag" | cmp -s - "$stage/x-ui/custom-release"; then
        echo "Custom release identity does not match $repository $tag." >&2
        return 1
    fi
    # Read by install.sh and update.sh after staging succeeds.
    # shellcheck disable=SC2034
    tag_version="$tag"
}

xui_service_unit_name() {
    case "$1" in
        ubuntu | debian | armbian) echo x-ui.service.debian ;;
        arch | manjaro | parch) echo x-ui.service.arch ;;
        *) echo x-ui.service.rhel ;;
    esac
}

xui_save_release_repository() {
    local env_file="$1" temp_file
    mkdir -p "$(dirname -- "$env_file")" || return 1
    temp_file=$(mktemp "${env_file}.XXXXXX") || return 1
    if { [[ ! -e "$env_file" ]] || sed -E '/^[[:space:]]*(export[[:space:]]+)?XUI_RELEASE_REPOSITORY[[:space:]]*=/d' "$env_file"; } > "$temp_file" &&
        printf '\nXUI_RELEASE_REPOSITORY=%s\n' "$XUI_RELEASE_REPOSITORY" >> "$temp_file" &&
        mv -f "$temp_file" "$env_file"; then
        return 0
    fi
    rm -f "$temp_file"
    return 1
}
