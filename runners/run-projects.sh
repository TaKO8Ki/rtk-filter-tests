#!/usr/bin/env bash
set -u -o pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

FILTER=${1:?usage: runners/run-projects.sh FILTER}
FILTER_RUNNER="$REPO_ROOT/filters/$FILTER/run-project.sh"
if [[ ! -x "$FILTER_RUNNER" ]]; then
    echo "missing executable filter runner: $FILTER_RUNNER" >&2
    exit 2
fi

catalog_rows=$("$REPO_ROOT/scripts/catalog.rb" "$FILTER") || exit 2
status=0
while IFS=$'\t' read -r project_id project_url project_revision; do
    if ! "$FILTER_RUNNER" "$project_id" "$project_url" "$project_revision"; then
        status=1
    fi
done <<< "$catalog_rows"

exit "$status"
