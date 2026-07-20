#!/usr/bin/env bash
set -u

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
RESULT_ROOT="$REPO_ROOT/.results"
WORK_ROOT="$REPO_ROOT/.work"

mkdir -p "$RESULT_ROOT" "$WORK_ROOT"

resolve_rtk_bin() {
    local candidate="${RTK_BIN:-}"

    if [[ -z "$candidate" ]]; then
        local workspace_candidate
        for workspace_candidate in \
            "$REPO_ROOT/../rtk_pr-752/target/debug/rtk" \
            "$REPO_ROOT/../rtk/target/debug/rtk"; do
            if [[ -x "$workspace_candidate" ]]; then
                candidate="$workspace_candidate"
                break
            fi
        done
    fi

    if [[ -z "$candidate" || ! -x "$candidate" ]]; then
        echo "RTK_BIN must point to an executable candidate binary" >&2
        return 1
    fi

    local candidate_dir
    candidate_dir=$(cd "$(dirname "$candidate")" && pwd)
    printf '%s/%s\n' "$candidate_dir" "$(basename "$candidate")"
}

print_result() {
    local status=$1
    local name=$2
    local detail=${3:-}
    printf '  %-4s  %s' "$status" "$name"
    if [[ -n "$detail" ]]; then
        printf ' — %s' "$detail"
    fi
    printf '\n'
}
