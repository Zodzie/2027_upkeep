#!/usr/bin/env python3
"""Selenium integration test for HAProxy Lua Dodger Game"""

import requests
import time

BASE_URL = "http://localhost:8099"

def test_health():
    """Test 1: Health check endpoint"""
    print("Test 1: Health check endpoint")
    resp = requests.get(f"{BASE_URL}/health")
    assert resp.status_code == 200, f"Heath check failed: {resp.text}"
    assert "healthy" in resp.text, f"Wrong response: {resp.text}"
    print("  ✓ Health check passed")

def test_start_game():
    """Test 2: Start new game"""
    print("Test 2: Start new game")
    resp = requests.get(f"{BASE_URL}/game/start")
    assert resp.status_code == 200, f"Start game failed: {resp.text}"
    data = resp.json()
    assert "game_id" in data, f"Missing game_id: {data}"
    game_id = data["game_id"]
    print(f"  ✓ Game started: {game_id}")
    return game_id

def test_initial_state(game_id):
    """Test 3: Verify initial state"""
    print("Test 3: Verify initial game state")
    resp = requests.get(f"{BASE_URL}/game/{game_id}")
    assert resp.status_code == 200, f"Get state failed: {resp.text}"
    data = resp.json()
    assert data["state"]["player_x"] == 0, f"Wrong initial x: {data}"
    print("  ✓ Initial state correct")

def test_movement(game_id):
    """Test 4: Movement test"""
    print("Test 4: Movement test")
    resp = requests.put(f"{BASE_URL}/game/{game_id}", json={"input": "d"})
    assert resp.status_code == 200, f"Movement failed: {resp.text}"
    data = resp.json()
    assert data["state"]["player_x"] == 1, f"Wrong x after d: {data}"
    print("  ✓ Movement test passed")

def test_multiple_movements(game_id):
    """Test 5: Multiple movements"""
    print("Test 5: Multiple movements")
    for move in ["w", "a", "s"]:
        requests.put(f"{BASE_URL}/game/{game_id}", json={"input": move})
    final = requests.get(f"{BASE_URL}/game/{game_id}").json()
    assert final["state"]["score"] == 4, f"Wrong score after moves: {final}"
    print("  ✓ Multiple movements test passed (score: {})".format(final["state"]["score"]))

def test_end_game(game_id):
    """Test 6: End game"""
    print("Test 6: End game")
    resp = requests.delete(f"{BASE_URL}/game/{game_id}")
    assert resp.status_code == 200, f"Delete failed: {resp.text}"
    print("  ✓ Game ended successfully")

def test_game_deleted(game_id):
    """Test 7: Verify game deletion"""
    print("Test 7: Verify game deletion")
    resp = requests.get(f"{BASE_URL}/game/{game_id}")
    assert resp.status_code == 404, f"Game should be deleted but got: {resp.text}"
    print("  ✓ Game correctly deleted")

def main():
    """Run all tests"""
    print("=" * 50)
    print("Running Selenium integration tests...")
    print("=" * 50 + "\n")
    
    try:
        test_health()
        game_id = test_start_game()
        test_initial_state(game_id)
        test_movement(game_id)
        test_multiple_movements(game_id)
        test_end_game(game_id)
        test_game_deleted(game_id)
        
        print("\n" + "=" * 50)
        print("All tests passed!")
        print("=" * 50)
    except AssertionError as e:
        print(f"\n✗ Test failed: {e}")
        return 1
    except Exception as e:
        print(f"\n✗ Unexpected error: {e}")
        return 1
    return 0

if __name__ == "__main__":
    exit(main())
