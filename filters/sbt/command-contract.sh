#!/usr/bin/env bash
set -u -o pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/runners/common.sh"

RTK=$(resolve_rtk_bin) || exit 2
PROBE_DIR=$(mktemp -d /tmp/rtk-filter-tests-sbt.XXXXXX)
PROBE_LOG="$PROBE_DIR/probe.log"
PROBE_OUT="$PROBE_DIR/output.log"
PASS_COUNT=0
FAIL_COUNT=0

cleanup() {
    rm -rf -- "$PROBE_DIR"
}
trap cleanup EXIT

cat > "$PROBE_DIR/sbt" <<'PROBE'
#!/usr/bin/env bash
set -u

{
    printf 'argv:'
    for arg in "$@"; do
        printf ' <%s>' "$arg"
    done
    printf '\n'
    if IFS= read -r line; then
        printf 'stdin:%s\n' "$line"
    else
        printf 'stdin:EOF\n'
    fi
} >> "${SBT_PROBE_LOG:?}"

if [[ "${SBT_PROBE_MODE:-}" == "unrecognized-failure" ]]; then
    echo "JVM bootstrap failed before SBT logging initialized" >&2
    exit 7
fi

case " ${*} " in
    *" run "*)
        echo "[info] READY"
        sleep "${SBT_PROBE_DELAY:-0}"
        echo "[info] DONE"
        ;;
    *" compile "*)
        echo "[success] Total time: 1 s"
        ;;
    *)
        echo "passthrough complete"
        ;;
esac
PROBE
chmod +x "$PROBE_DIR/sbt"
: > "$PROBE_LOG"

pass() {
    PASS_COUNT=$((PASS_COUNT + 1))
    print_result PASS "$1" "${2:-}"
}

fail() {
    FAIL_COUNT=$((FAIL_COUNT + 1))
    print_result FAIL "$1" "${2:-}"
}

echo "SBT command-contract checks"
echo "RTK: $RTK"

printf 'flag-input\n' | env \
    PATH="$PROBE_DIR:$PATH" \
    SBT_PROBE_LOG="$PROBE_LOG" \
    "$RTK" sbt -batch -J-Xmx64m -Dsbt.probe=yes compile \
    > "$PROBE_OUT" 2>&1

if grep -Fq 'argv: <-batch> <-J-Xmx64m> <-Dsbt.probe=yes> <compile>' "$PROBE_LOG"; then
    pass "SBT/JVM flags forwarded"
else
    fail "SBT/JVM flags forwarded" "observed $(head -1 "$PROBE_LOG")"
fi

if grep -Fq 'stdin:flag-input' "$PROBE_LOG"; then
    pass "compile child receives stdin"
else
    fail "compile child receives stdin" "observed $(tail -1 "$PROBE_LOG")"
fi

: > "$PROBE_LOG"
printf 'console-input\n' | env \
    PATH="$PROBE_DIR:$PATH" \
    SBT_PROBE_LOG="$PROBE_LOG" \
    "$RTK" sbt console > "$PROBE_OUT" 2>&1

if grep -Fq 'stdin:console-input' "$PROBE_LOG"; then
    pass "passthrough subcommand preserves stdin"
else
    fail "passthrough subcommand preserves stdin" "observed $(tail -1 "$PROBE_LOG")"
fi

: > "$PROBE_LOG"
: > "$PROBE_OUT"
env PATH="$PROBE_DIR:$PATH" \
    SBT_PROBE_LOG="$PROBE_LOG" \
    SBT_PROBE_DELAY=2 \
    "$RTK" sbt run > "$PROBE_OUT" 2>&1 &
stream_pid=$!
sleep 0.5
if grep -Fq 'READY' "$PROBE_OUT"; then
    pass "sbt run streams progressive output"
else
    fail "sbt run streams progressive output" "READY was buffered"
fi
wait "$stream_pid" || true

set +e
failure_output=$(env \
    PATH="$PROBE_DIR:$PATH" \
    SBT_PROBE_LOG="$PROBE_LOG" \
    SBT_PROBE_MODE=unrecognized-failure \
    "$RTK" sbt compile 2>&1)
failure_status=$?
set -e

if [[ $failure_status -eq 7 ]]; then
    pass "unrecognized compile failure preserves exit code" "exit 7"
else
    fail "unrecognized compile failure preserves exit code" "exit $failure_status"
fi

if grep -Fq 'JVM bootstrap failed' <<< "$failure_output" \
    && ! grep -Fq 'sbt compile: Success' <<< "$failure_output"; then
    pass "unrecognized compile failure preserves diagnostics"
else
    fail "unrecognized compile failure preserves diagnostics" "output: ${failure_output//$'\n'/ | }"
fi

printf '\nResults: %d passed, %d failed\n' "$PASS_COUNT" "$FAIL_COUNT"
exit "$FAIL_COUNT"
