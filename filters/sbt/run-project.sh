#!/usr/bin/env bash
set -euo pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/runners/common.sh"

PROJECT_ID=${1:?repository id is required}
PROJECT_URL=${2:?repository URL is required}
PROJECT_REVISION=${3:?repository revision is required}
RTK=$(resolve_rtk_bin) || exit 2
IMAGE=${SBT_DOCKER_IMAGE:-sbtscala/scala-sbt:eclipse-temurin-17.0.19_10_1.12.13_3.3.8@sha256:5961583e0e794b0c7d830ada376b7d30180d47d02a7a939fe1ba17a277d5cd37}
PROJECT_DIR="$WORK_ROOT/$PROJECT_ID"
CASE_SCRIPT="$REPO_ROOT/cases/$PROJECT_ID/sbt.sh"
PROJECT_RESULTS="$RESULT_ROOT/sbt/$PROJECT_ID"

if [[ ! "$PROJECT_ID" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
    echo "invalid repository id: $PROJECT_ID" >&2
    exit 2
fi
if [[ ! -f "$CASE_SCRIPT" ]]; then
    echo "missing case script: $CASE_SCRIPT" >&2
    exit 2
fi
if ! command -v docker >/dev/null 2>&1; then
    echo "docker is required for SBT project tests" >&2
    exit 2
fi

mkdir -p "$PROJECT_DIR" "$PROJECT_RESULTS"
if [[ ! -d "$PROJECT_DIR/.git" ]]; then
    git init "$PROJECT_DIR"
    git -C "$PROJECT_DIR" remote add origin "$PROJECT_URL"
else
    git -C "$PROJECT_DIR" remote set-url origin "$PROJECT_URL"
fi
if ! git -C "$PROJECT_DIR" cat-file -e "$PROJECT_REVISION^{commit}" 2>/dev/null; then
    git -C "$PROJECT_DIR" fetch --depth 1 origin "$PROJECT_REVISION"
fi
git -C "$PROJECT_DIR" switch --detach "$PROJECT_REVISION" >/dev/null

if ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    echo "Pulling pinned SBT image: $IMAGE"
    docker pull "$IMAGE"
fi

echo "SBT real-project check"
echo "project: $PROJECT_ID@$PROJECT_REVISION"
echo "RTK: $RTK"
echo "image: $IMAGE"

set +e
docker run --rm -i \
    --entrypoint /bin/bash \
    -v "$RTK:/usr/local/bin/rtk:ro" \
    -v "$PROJECT_DIR:/corpus/project:ro" \
    -v "$CASE_SCRIPT:/harness/case.sh:ro" \
    -v "$REPO_ROOT/lib/compare.sh:/harness/compare.sh:ro" \
    -v "$REPO_ROOT/filters/sbt/validate.sh:/harness/validate.sh:ro" \
    -v "$PROJECT_RESULTS:/results" \
    -v "rtk-filter-tests-$PROJECT_ID-coursier:/root/.cache/coursier" \
    -v "rtk-filter-tests-$PROJECT_ID-ivy2:/root/.ivy2" \
    -v "rtk-filter-tests-$PROJECT_ID-sbt:/root/.sbt" \
    "$IMAGE" -s <<'CONTAINER' | tee "$PROJECT_RESULTS/summary.log"
set -euo pipefail

mkdir -p /work/native /work/filtered
cp -a /corpus/project/. /work/native/
cp -a /corpus/project/. /work/filtered/
git config --global --add safe.directory /work/native
git config --global --add safe.directory /work/filtered

export RTK_BIN=/usr/local/bin/rtk
export RESULT_DIR=/results
export NATIVE_PROJECT_DIR=/work/native
export FILTERED_PROJECT_DIR=/work/filtered

source /harness/compare.sh
source /harness/validate.sh
source /harness/case.sh
finish_results
CONTAINER
docker_status=${PIPESTATUS[0]}
set -e

exit "$docker_status"
