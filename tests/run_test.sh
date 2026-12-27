#!/bin/bash
# Selenium integration test for HAProxy Lua Dodger Game
# Exit code 0 = all tests passed (until loop stops)
# Exit code 1 = any test failed (until loop retries)

echo "========================================="
echo "Starting Selenium integration tests..."
echo "========================================="

ALL_PASSED=true

# Test 1: Health check
echo "Test 1: Health check endpoint"
HEALTH_RESPONSE=$(curl -s http://localhost:8099/health)
if echo "$HEALTH_RESPONSE" | grep -q '"status":"healthy"'; then
    echo "  ✓ Health check passed"
else
    echo "  ✗ Health check failed: $HEALTH_RESPONSE"
    ALL_PASSED=false
fi

# Test 2: Start game
echo "Test 2: Start new game"
GAME_RESPONSE=$(curl -s http://localhost:8099/game/start)
if echo "$GAME_RESPONSE" | grep -q '"game_id"'; then
    GAME_ID=$(echo "$GAME_RESPONSE" | grep -o 'game_[0-9]*' | tail -1)
    echo "  ✓ Game started: $GAME_ID"
else
    echo "  ✗ Failed to start game: $GAME_RESPONSE"
    ALL_PASSED=false
fi

# Skip remaining tests if game_id not found
if [ -z "$GAME_ID" ]; then
    echo ""
    echo "========================================="
    echo "TESTS FAILED - Cannot proceed without valid game_id"
    echo "========================================="
    exit 1
fi

# Test 3: Verify initial state
echo "Test 3: Verify initial game state"
INIT_STATE=$(curl -s http://localhost:8099/game/$GAME_ID)
if echo "$INIT_STATE" | grep -q '"player_x":0'; then
    echo "  ✓ Initial state correct"
else
    echo "  ✗ Initial state incorrect: $INIT_STATE"
    ALL_PASSED=false
fi

# Test 4: Movement (d = right)
echo "Test 4: Movement test"
MOVEMENT_RESPONSE=$(curl -s -X PUT -H "Content-Type: application/json" -d '{"input":"d"}' http://localhost:8099/game/$GAME_ID)
if echo "$MOVEMENT_RESPONSE" | grep -q '"player_x":1'; then
    echo "  ✓ Movement test passed"
else
    echo "  ✗ Movement failed: $MOVEMENT_RESPONSE"
    ALL_PASSED=false
fi

# Test 5: Multiple movements
echo "Test 5: Multiple movements"
curl -s -X PUT -H "Content-Type: application/json" -d '{"input":"w"}' http://localhost:8099/game/$GAME_ID > /dev/null
curl -s -X PUT -H "Content-Type: application/json" -d '{"input":"a"}' http://localhost:8099/game/$GAME_ID > /dev/null
curl -s -X PUT -H "Content-Type: application/json" -d '{"input":"s"}' http://localhost:8099/game/$GAME_ID > /dev/null

FINAL_STATE=$(curl -s http://localhost:8099/game/$GAME_ID)
TOTAL_MOVEMENTS=$(echo "$FINAL_STATE" | grep -o '"score":[0-9]*' | cut -d':' -f2 | tr -d '"')
if [ "$TOTAL_MOVEMENTS" = "4" ]; then
    echo "  ✓ Multiple movements test passed (score: $TOTAL_MOVEMENTS)"
else
    echo "  ✗ Multiple movements failed, expected score 4, got: $TOTAL_MOVEMENTS"
    ALL_PASSED=false
fi

# Test 6: End game
echo "Test 6: End game"
END_RESPONSE=$(curl -s -X DELETE http://localhost:8099/game/$GAME_ID)
if echo "$END_RESPONSE" | grep -q '"message"'; then
    echo "  ✓ Game ended successfully"
else
    echo "  ✗ Failed to end game: $END_RESPONSE"
    ALL_PASSED=false
fi

# Test 7: Verify game deleted
echo "Test 7: Verify game deletion"
GAME_CHECK=$(curl -s http://localhost:8099/game/$GAME_ID)
if echo "$GAME_CHECK" | grep -q '"error"'; then
    echo "  ✓ Game correctly deleted (404 expected)"
else
    echo "  ✗ Game not deleted properly"
    ALL_PASSED=false
fi

echo ""
echo "========================================="
if [ "$ALL_PASSED" = true ]; then
    echo "All Selenium integration tests PASSED!"
    echo "========================================="
    exit 0  # until loop stops here - test succeeds
else
    echo "Some tests FAILED - will retry"
    echo "========================================="
    exit 1  # until loop continues - test failed
fi
