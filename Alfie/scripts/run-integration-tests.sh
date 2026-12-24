#!/bin/bash

# Builds and boots the Mock BFF, runs one build-for-testing, then the AlfieIntegration and AlfieUI
# test plans against it without rebuilding, and tears the BFF down on exit. --skip-build reuses the
# products of an earlier build-for-testing (verify.sh's build step).
# ALFIE_BFF_START_CMD overrides the start command (e.g. a Live BFF platform); set
# ALFIE_BFF_PLATFORM=mock alongside it if the override still boots the Mock BFF, or
# ALFIE_BFF_PLATFORM=shopify if it boots a Live BFF on Shopify (runs the tests only the Mock BFF and Shopify can answer).
# The Mock BFF boots with a throwaway API key for the ios channel, so a seeded Customer can sign in;
# the tests and the app under UI test send it. With ALFIE_BFF_START_CMD, set ALFIE_BFF_API_KEY to
# a key that BFF accepts (unset: no key is sent, and the sign-in tests skip).
# ALFIE_XCODEBUILD_ARGS adds space-separated flags to this script's xcodebuild calls (CI's package
# flags).
# Every run writes the BFF checkout's node_modules and dist (yarn install + build); its git refs are
# never touched. The BFF's output goes to /tmp/alfie_bff.log.

set -o pipefail
set -m  # job control: backgrounded BFF becomes its own process group leader so we can kill the whole tree

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
PROJECT_FILE="$PROJECT_DIR/Alfie/Alfie.xcodeproj"
SCHEME="Alfie"
BUILD_LOG="/tmp/alfie_bff_tests_build.log"
BFF_LOG="/tmp/alfie_bff.log"

SKIP_BUILD=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --skip-build) SKIP_BUILD=true; shift ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

source "$(dirname "${BASH_SOURCE[0]}")/simulator.sh"
source "$(dirname "${BASH_SOURCE[0]}")/ci-log.sh"
source "$(dirname "${BASH_SOURCE[0]}")/runner-stall.sh"

BFF_PATH="${ALFIE_BFF_PATH:-$PROJECT_DIR/../Alfie-BFF}"
export ALFIE_BFF_BASE_URL="${ALFIE_BFF_BASE_URL:-http://localhost:3000}"  # origin only; service appends /graphql
ALFIE_BFF_BASE_URL="${ALFIE_BFF_BASE_URL%/}"  # drop any trailing slash so we never build `//graphql`
# Port for the stale-server preflight: explicit :port if present, else the scheme default.
_hostport="${ALFIE_BFF_BASE_URL#*://}"  # strip scheme
_hostport="${_hostport%%/*}"            # strip any path
case "$_hostport" in
    *:*) BFF_PORT="${_hostport##*:}" ;;
    *)   case "$ALFIE_BFF_BASE_URL" in https://*) BFF_PORT=443 ;; *) BFF_PORT=80 ;; esac ;;
esac
GRAPHQL_URL="$ALFIE_BFF_BASE_URL/graphql"
READINESS_TIMEOUT=60

fail() {
    echo "❌ $1"
    summarize_stage "Integration tests" not-run
    summarize_stage "UI tests" not-run
    exit 1
}
fail_with_bff_log() { tail -n 40 "$BFF_LOG"; fail "$1 (log: $BFF_LOG)"; }

warn_if_bff_checkout_differs_from_main() {
    git -C "$BFF_PATH" rev-parse --git-dir >/dev/null 2>&1 || return 0

    local branch
    branch="$(git -C "$BFF_PATH" symbolic-ref --short -q HEAD || echo "detached HEAD")"
    if [ "$branch" != "main" ]; then
        echo "⚠️  BFF checkout at $BFF_PATH is on '$branch', not main; CI tests against main."
    fi

    local remote_main
    remote_main="$(GIT_TERMINAL_PROMPT=0 GIT_SSH_COMMAND="ssh -o BatchMode=yes -o ConnectTimeout=5" \
        git -C "$BFF_PATH" ls-remote origin refs/heads/main 2>/dev/null | cut -f1)"
    if [ -n "$remote_main" ] && ! git -C "$BFF_PATH" merge-base --is-ancestor "$remote_main" HEAD 2>/dev/null; then
        echo "⚠️  BFF checkout at $BFF_PATH is behind origin/main ($remote_main); CI tests against main."
    fi
}

# --- Prerequisites -----------------------------------------------------------
command -v node >/dev/null 2>&1 || fail "node not found — install Node to run the BFF."
command -v yarn >/dev/null 2>&1 || fail "yarn not found — install it (corepack enable, or brew install yarn) to build the BFF."
[ -d "$BFF_PATH" ] || fail "BFF repo not found at '$BFF_PATH'. Clone Alfie-BFF as a sibling or set ALFIE_BFF_PATH."

if [ -n "$ALFIE_BFF_START_CMD" ]; then
    BFF_START_CMD="$ALFIE_BFF_START_CMD"
    ALFIE_BFF_PLATFORM="${ALFIE_BFF_PLATFORM:-custom}"
else
    command -v openssl >/dev/null 2>&1 || fail "openssl not found — needed for the Mock BFF's throwaway JWT secret."
    # A throwaway JWT secret and API key: only seeded Mock Customers can sign in, so nothing is
    # signed that outlives the run. Explicit env wins over the BFF's own .env.
    BFF_JWT_SECRET="$(openssl rand -hex 32)"
    [ -n "$BFF_JWT_SECRET" ] || fail "openssl rand produced no JWT secret."
    export BFF_JWT_SECRET
    ALFIE_BFF_API_KEY="$(openssl rand -hex 16)"
    [ -n "$ALFIE_BFF_API_KEY" ] || fail "openssl rand produced no API key."
    BFF_START_CMD="PLATFORM=mock AUTH_DISABLED=false BFF_API_KEYS=$ALFIE_BFF_API_KEY:ios PORT=$BFF_PORT MOCK_ASSETS_BASE_URL=$(printf '%q' "$ALFIE_BFF_BASE_URL") node dist/main"
    ALFIE_BFF_PLATFORM=mock
fi
export TEST_RUNNER_ALFIE_BFF_PLATFORM="$ALFIE_BFF_PLATFORM"
export TEST_RUNNER_ALFIE_BFF_API_KEY="${ALFIE_BFF_API_KEY:-}"

if [ "$ALFIE_BFF_PLATFORM" = mock ]; then
    PHASE_STARTED=$SECONDS
    ALFIE_BFF_PATH="$BFF_PATH" "$PROJECT_DIR/Alfie/scripts/generate-seed-anchors.sh" --check || fail "SeedAnchors drifted from the BFF's seed anchors."
    log_elapsed "SeedAnchors check" "$PHASE_STARTED"
fi

# --- Simulator ---------------------------------------------------------------
if [ -n "$CI" ] && [ -z "$(pinned_iphone_udid)" ]; then
    fail "$NO_PINNED_IPHONE"
fi
SIMULATOR_ID="$(preferred_iphone_udid)"
[ -n "$SIMULATOR_ID" ] || fail "No iPhone simulator found. Install one via Xcode."
DESTINATION="id=$SIMULATOR_ID"
echo "📱 Using simulator: $(simulator_name "$SIMULATOR_ID") ($SIMULATOR_ID)"
start_booting "$SIMULATOR_ID"

if [ "$SKIP_BUILD" = true ]; then
    echo "⏭️  Skipping build-for-testing (reusing the earlier build)"
else
    echo "🔨 build-for-testing (log: $BUILD_LOG)..."
    run_logged "build-for-testing" "$BUILD_LOG" \
        xcodebuild build-for-testing \
        -project "$PROJECT_FILE" \
        -scheme "$SCHEME" \
        -destination "$DESTINATION" \
        "${XCODEBUILD_ARGS[@]}" || fail "build-for-testing failed (log: $BUILD_LOG)"
fi

warn_if_bff_checkout_differs_from_main
echo "🔖 BFF: $(git -C "$BFF_PATH" rev-parse HEAD 2>/dev/null || echo unknown) ($BFF_PATH)"
echo "🧩 BFF platform: $ALFIE_BFF_PLATFORM"

PHASE_STARTED=$SECONDS
echo "📦 Installing and building the BFF (yarn)..."
log_group "BFF yarn install and build"
( cd "$BFF_PATH" && yarn install --frozen-lockfile && yarn build )
BFF_BUILD_RESULT=$?
log_endgroup
[ "$BFF_BUILD_RESULT" -eq 0 ] || fail "yarn install/build failed in $BFF_PATH"

# --- Pre-flight: refuse to reuse a stale server ------------------------------
if lsof -i ":$BFF_PORT" -sTCP:LISTEN >/dev/null 2>&1; then
    fail "Port $BFF_PORT is already in use. Stop the process holding it before running integration tests."
fi

# --- Boot the BFF in its own process group -----------------------------------
echo "🚀 Booting BFF: $BFF_START_CMD (cwd: $BFF_PATH, log: $BFF_LOG)"
# Run via `bash -c` so ALFIE_BFF_START_CMD overrides with quoting/compound commands work; for a
# single command bash execs it directly, so it still becomes the process-group leader.
( cd "$BFF_PATH" && exec bash -c "$BFF_START_CMD" ) >"$BFF_LOG" 2>&1 &
BFF_PGID=$!
# Kill the whole process group (npm spawns child node procs that a plain `kill $PID` would orphan).
trap 'kill_stall_capture; echo "🧹 Stopping BFF..."; kill -- -"$BFF_PGID" 2>/dev/null' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# --- Wait for GraphQL readiness ----------------------------------------------
echo "⏳ Waiting for GraphQL at $GRAPHQL_URL (timeout ${READINESS_TIMEOUT}s)..."
ready=false
for _ in $(seq 1 "$READINESS_TIMEOUT"); do
    if ! kill -0 "$BFF_PGID" 2>/dev/null; then
        fail_with_bff_log "BFF process exited before becoming ready"
    fi
    # A POST with a trivial query uniquely identifies a live GraphQL endpoint (a GET returns
    # 200-landing/404/405 inconsistently).
    body="$(curl -s -X POST "$GRAPHQL_URL" \
        -H 'Content-Type: application/json' \
        ${ALFIE_BFF_API_KEY:+-H "Authorization: Bearer $ALFIE_BFF_API_KEY"} \
        --data '{"query":"{__typename}"}' 2>/dev/null)"
    if echo "$body" | grep -q '"data"\|"errors"'; then
        ready=true
        break
    fi
    sleep 1
done
[ "$ready" = true ] || fail_with_bff_log "BFF did not become ready at $GRAPHQL_URL within ${READINESS_TIMEOUT}s"
echo "✅ BFF is ready."
log_elapsed "BFF install, build and boot" "$PHASE_STARTED"

# Guards against a false green: xcodebuild exits 0 when every test XCTSkips, so zero executed test
# cases fails the plan.
run_plan() {
    local plan="$1" log="$2" bundle="$3"
    echo ""
    echo "🧪 Running $plan test plan (test-without-building)..."
    rm -rf "$bundle"
    [ "$plan" != AlfieUI ] || start_stall_capture ui "$plan" "$SIMULATOR_ID" "$log"
    run_logged "$plan test plan" "$log" \
        xcodebuild test-without-building \
        -project "$PROJECT_FILE" \
        -scheme "$SCHEME" \
        -testPlan "$plan" \
        -destination "$DESTINATION" \
        -resultBundlePath "$bundle" \
        "${XCODEBUILD_ARGS[@]}"
    local result=$?
    [ "$plan" != AlfieUI ] || stop_stall_capture "$result"

    if [ "$result" -ne 0 ]; then
        echo "❌ $plan TESTS FAILED (log: $log, results: $bundle)"
        return "$result"
    fi
    local executed
    executed=$(grep -cE "Test Case '.*' (passed|failed)" "$log" || true)
    if [ "$executed" -eq 0 ]; then
        echo "❌ $plan TESTS DID NOT RUN — 0 tests executed (all skipped)."
        echo "   Every test skipped; see the skip reasons in $log."
        return 1
    fi
    echo "✅ $plan TESTS PASSED ($executed executed)"
}

PHASE_STARTED=$SECONDS
run_plan AlfieIntegration /tmp/alfie_integration_test.log /tmp/alfie_integration_test.xcresult
INTEGRATION_RESULT=$?
summarize_stage "Integration tests" "$INTEGRATION_RESULT" $((SECONDS - PHASE_STARTED))
# A cold-booting simulator refuses to launch the UI test runner ("Busy: Application failed preflight
# checks"), so wait for the boot to finish first.
if ! wait_for_boot "$SIMULATOR_ID"; then
    echo "❌ Simulator $SIMULATOR_ID did not boot within ${BOOT_TIMEOUT}s; AlfieUI not run."
    summarize_stage "UI tests" not-run
    UI_RESULT=1
elif ! disable_password_autofill "$SIMULATOR_ID"; then
    echo "❌ Could not turn off AutoFill Passwords on $SIMULATOR_ID; AlfieUI not run."
    summarize_stage "UI tests" not-run
    UI_RESULT=1
else
    PHASE_STARTED=$SECONDS
    run_plan AlfieUI /tmp/alfie_ui_test.log /tmp/alfie_ui_test.xcresult
    UI_RESULT=$?
    summarize_stage "UI tests" "$UI_RESULT" $((SECONDS - PHASE_STARTED))
    use_light_appearance "$SIMULATOR_ID" || echo "⚠️  Could not reset $SIMULATOR_ID to light appearance."
fi

[ "$INTEGRATION_RESULT" -eq 0 ] && [ "$UI_RESULT" -eq 0 ] && exit 0
exit 1
