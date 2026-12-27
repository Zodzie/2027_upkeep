#!/bin/sh
set -eu

# Auto-detect host port from running HAProxy container, fallback to ./haproxy.cfg bind port
DETECTED_PORT=$(docker ps --filter "ancestor=haproxy" --format '{{.Ports}}' 2>/dev/null | grep -oE '(0\.0\.0\.0|127\.0\.0\.1|:::):[0-9]+' | head -n1 | grep -oE '[0-9]+$' || true)
if [ -z "$DETECTED_PORT" ] && [ -f "./haproxy.cfg" ]; then
    DETECTED_PORT=$(grep -E '^\s*bind\s+' ./haproxy.cfg | head -n1 | grep -oE '[0-9]+' | tail -n1 || true)
fi

BASE_URL="${BASE_URL:-http://127.0.0.1:${DETECTED_PORT:-80}}"

is_completed() {
    # 1. Fail if any unchecked tasks remain in state.md
    if grep -q '^\s*- \[ \]' state.md; then
        return 1
    fi

    # 2. Fail if duplicate compose files or stray backup files still exist
    if [ -f "./docker-compose.yml" ] && [ -f "./docker-compose.yaml" ]; then
        return 1
    fi
    if ls ./*.bak ./*~ ./cookies.txt 2>/dev/null | grep -q .; then
        return 1
    fi

    # 3. Fail if any <script> tags exist in local Lua files
    if grep -rqi '<script' ./*.lua 2>/dev/null; then
        return 1
    fi

    # 4. Verify live HAProxy root endpoint responds with expected HTTP header metadata
    ROOT_HDRS=$(curl -s -i -L "$BASE_URL/" || true)
    [ -n "$ROOT_HDRS" ] || return 1
    echo "$ROOT_HDRS" | grep -qi '^Cache-Control:.*no-store' || return 1
    echo "$ROOT_HDRS" | grep -qi '^X-' || return 1
    echo "$ROOT_HDRS" | grep -qi '<script' && return 1

    # 5. Verify /status page always loads with HTTP 200 OK, no-store, X-* headers, and zero JS
    STATUS_RESP=$(curl -s -i "$BASE_URL/status" || true)
    echo "$STATUS_RESP" | head -n1 | grep -q '200' || return 1
    echo "$STATUS_RESP" | grep -qi '^Cache-Control:.*no-store' || return 1
    echo "$STATUS_RESP" | grep -qi '^X-' || return 1
    echo "$STATUS_RESP" | grep -qi '<script' && return 1

    return 0
}

MAX_LOOPS=20
COUNT=0
RETRY_HINT=""

while ! is_completed; do
    COUNT=$((COUNT + 1))
    if [ "$COUNT" -gt "$MAX_LOOPS" ]; then
        echo "Reached max iterations ($MAX_LOOPS). Stopping."
        exit 1
    fi

    echo "=== Loop $COUNT (Target: $BASE_URL): Running agent ==="

    if opencode run "Read AGENTS.md and state.md. $RETRY_HINT Complete the next unchecked task using small targeted reads/edits (never cat whole large files), verify with curl -i, and update state.md."; then
        RETRY_HINT=""
    else
        EXIT_CODE=$?
        echo "Warning: opencode exited with code $EXIT_CODE. Retrying next loop..."
        RETRY_HINT="NOTE: The previous run failed or hit an output token limit—make smaller, targeted edits instead of rewriting large files."
        sleep 3
    fi

    sleep 2
done

rm -f /tmp/cookies.txt
echo "Directory cleaned up, all tasks completed, and verified against $BASE_URL!"

