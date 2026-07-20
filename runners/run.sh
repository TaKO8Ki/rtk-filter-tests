#!/usr/bin/env bash
set -u

RUNNER_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
FILTER=${1:?usage: runners/run.sh FILTER}
STATUS=0

if ! "$RUNNER_DIR/run-contract.sh" "$FILTER"; then
    STATUS=1
fi

if ! "$RUNNER_DIR/run-projects.sh" "$FILTER"; then
    STATUS=1
fi

exit "$STATUS"
