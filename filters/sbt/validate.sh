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

assert_sbt_compile_summary() {
    local name=$1
    if [[ $FILTERED_STATUS -eq 0 ]] \
        && grep -Eq '^sbt compile: (Success|[0-9]+ sources)' "$FILTERED_LOG"; then
        pass "$name"
    else
        fail "$name" "$(tail -5 "$FILTERED_LOG" | tr '\n' ' ')"
    fi
}

assert_command_status() {
    local name=$1
    local expected=$2
    if [[ $NATIVE_STATUS -eq $expected && $FILTERED_STATUS -eq $expected ]]; then
        pass "$name" "exit $expected"
    else
        fail "$name" "native=$NATIVE_STATUS filtered=$FILTERED_STATUS expected=$expected"
    fi
}

assert_both_outputs_contain() {
    local name=$1
    local expected=$2
    local missing=()
    grep -Fq "$expected" "$NATIVE_LOG" || missing+=(native)
    grep -Fq "$expected" "$FILTERED_LOG" || missing+=(filtered)

    if [[ ${#missing[@]} -eq 0 ]]; then
        pass "$name" "found: $expected"
    else
        fail "$name" "missing from ${missing[*]} output: $expected"
    fi
}
