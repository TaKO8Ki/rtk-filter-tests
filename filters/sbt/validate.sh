#!/usr/bin/env bash

assert_sbt_test_summary() {
    local name=$1
    if [[ $FILTERED_STATUS -eq 0 ]] \
        && grep -Eq 'sbt test: [0-9]+ passed' "$FILTERED_LOG"; then
        pass "$name"
    else
        fail "$name" "$(tail -5 "$FILTERED_LOG" | tr '\n' ' ')"
    fi
}
