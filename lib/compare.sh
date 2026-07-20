#!/usr/bin/env bash

PASS_COUNT=0
FAIL_COUNT=0
NATIVE_LOG=
FILTERED_LOG=
NATIVE_STATUS=
FILTERED_STATUS=

pass() {
    PASS_COUNT=$((PASS_COUNT + 1))
    printf '  PASS  %s' "$1"
    if [[ -n "${2:-}" ]]; then printf ' — %s' "$2"; fi
    printf '\n'
}

fail() {
    FAIL_COUNT=$((FAIL_COUNT + 1))
    printf '  FAIL  %s' "$1"
    if [[ -n "${2:-}" ]]; then printf ' — %s' "$2"; fi
    printf '\n'
}

print_command() {
    local label=$1
    shift
    printf '%s:' "$label"
    printf ' %q' "$@"
    printf '\n'
}

capture_in() {
    local output_file=$1
    local directory=$2
    shift 2
    set +e
    if [[ -n "${COMMAND_TIMEOUT:-}" ]]; then
        (
            cd "$directory"
            timeout --signal=TERM --kill-after=5s "$COMMAND_TIMEOUT" "$@"
        ) > "$output_file" 2>&1
    else
        (cd "$directory" && "$@") > "$output_file" 2>&1
    fi
    CAPTURE_STATUS=$?
    set -e
}

print_capture_command() {
    local label=$1
    shift
    if [[ -n "${COMMAND_TIMEOUT:-}" ]]; then
        print_command "$label" timeout --signal=TERM --kill-after=5s "$COMMAND_TIMEOUT" "$@"
    else
        print_command "$label" "$@"
    fi
}

prepare_command() {
    echo "Preparing native and filtered worktrees"
    capture_in "$RESULT_DIR/prepare-native.log" "$NATIVE_PROJECT_DIR" "$@"
    if [[ $CAPTURE_STATUS -ne 0 ]]; then
        fail "native preparation" "exit $CAPTURE_STATUS"
    fi

    capture_in "$RESULT_DIR/prepare-filtered.log" "$FILTERED_PROJECT_DIR" "$@"
    if [[ $CAPTURE_STATUS -ne 0 ]]; then
        fail "filtered preparation" "exit $CAPTURE_STATUS"
    fi
}

compare_command() {
    local case_id=$1
    shift

    NATIVE_LOG="$RESULT_DIR/$case_id-native.log"
    FILTERED_LOG="$RESULT_DIR/$case_id-filtered.log"

    print_capture_command "Native command" "$@"
    print_capture_command "RTK command" "$RTK_BIN" "$@"

    capture_in "$NATIVE_LOG" "$NATIVE_PROJECT_DIR" "$@"
    NATIVE_STATUS=$CAPTURE_STATUS
    capture_in "$FILTERED_LOG" "$FILTERED_PROJECT_DIR" "$RTK_BIN" "$@"
    FILTERED_STATUS=$CAPTURE_STATUS

    if [[ $NATIVE_STATUS -eq $FILTERED_STATUS ]]; then
        pass "$case_id exit status" "exit $FILTERED_STATUS"
    else
        fail "$case_id exit status" "native=$NATIVE_STATUS filtered=$FILTERED_STATUS"
    fi

    local native_words filtered_words reduction reduction_tenths
    native_words=$(wc -w < "$NATIVE_LOG")
    filtered_words=$(wc -w < "$FILTERED_LOG")
    if [[ $native_words -gt 0 ]]; then
        reduction_tenths=$(( (native_words - filtered_words) * 1000 / native_words ))
        if [[ $reduction_tenths -ge 0 ]]; then
            reduction="$((reduction_tenths / 10)).$((reduction_tenths % 10))% reduction"
        else
            reduction_tenths=$(( -reduction_tenths ))
            reduction="-$((reduction_tenths / 10)).$((reduction_tenths % 10))% reduction"
        fi
    else
        reduction="reduction unavailable"
    fi
    if [[ $filtered_words -lt $native_words ]]; then
        pass "$case_id output reduced" "$native_words -> $filtered_words words ($reduction)"
    else
        fail "$case_id output reduced" "$native_words -> $filtered_words words ($reduction)"
    fi
}

finish_results() {
    printf '\nResults: %d passed, %d failed\n' "$PASS_COUNT" "$FAIL_COUNT"
    exit "$FAIL_COUNT"
}
