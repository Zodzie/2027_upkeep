#!/bin/sh
# Run Selenium integration test against HAProxy Lua Dodger Game

cd "$(dirname "$0")" || exit 1

echo "=== Running Selenium Test ==="

# Check if docker-compose is up
if ! docker-compose ps > /dev/null 2>&1; then
    echo "Docker containers not running. Start with: docker-compose up -d"
    exit 1
fi

# Wait for haproxy to be ready
echo "Waiting for HAProxy to be ready..."
MAX_WAIT=30
COUNT=0
until curl -s http://localhost:8099/health | grep -q "healthy"; do
    COUNT=$((COUNT + 1))
    sleep 2
    [ "$COUNT" -gt "$MAX_WAIT" ] && echo "HAProxy not ready after $MAX_WAIT seconds" && exit 1
done
echo "HAProxy is healthy!"

# Run the test script (Python with subprocess calls for HAProxy)
python3 tests/selenium_test.py

TEST_RESULT=$?
echo ""
echo "=== Test completed with exit code: $TEST_RESULT ==="

exit $TEST_RESULT
