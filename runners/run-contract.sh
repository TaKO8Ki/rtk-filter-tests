#!/usr/bin/env bash
set -u

REPO_ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
FILTER=${1:?usage: runners/run-contract.sh FILTER}
CONTRACT="$REPO_ROOT/filters/$FILTER/command-contract.sh"

if [[ ! -x "$CONTRACT" ]]; then
    echo "missing executable command contract: $CONTRACT" >&2
    exit 2
fi

exec "$CONTRACT"
