#!/usr/bin/env python3
from flask import Flask, jsonify, request
import json

app = Flask(__name__)

# Global game state storage
games = {}
game_counter = 0

@app.route('/health', methods=['GET'])
def health():
    return jsonify({"status": "healthy"})

@app.route('/game/start', methods=['GET'])
def init_game():
    global game_counter
    game_counter += 1
    game_id = f"game_{game_counter}"
    games[game_id] = {
        "player_x": 0,
        "player_y": 0,
        "player_dir": "down",
        "apples_eaten": 0,
        "score": 0,
        "alive": True
    }
    return jsonify({
        "message": "Game started!",
        "game_id": game_id,
        "state": games[game_id]
    })

@app.route('/game/<game_id>', methods=['GET', 'PUT', 'POST'])
def game_handler(game_id):
    if game_id not in games:
        return jsonify({"error": f"Game {game_id} not found"}), 404
    
    state = games[game_id]
    
    if request.method == 'GET':
        return jsonify({
            "game_id": game_id,
            "state": state
        })
    elif request.method in ('PUT', 'POST'):
        # Get input from data field
        input_str = request.get_json().get('input', '') if request.is_json else ''
        
        # Process input: single character movement
        dx = 0
        dy = 0
        
        if input_str in ['w', 'W']:
            dy = -1
        elif input_str in ['s', 'S']:
            dy = 1
        elif input_str in ['a', 'A']:
            dx = -1
        elif input_str in ['d', 'D']:
            dx = 1
        
        # Update position
        state['player_x'] += dx
        state['player_y'] += dy
        
        # Simple scoring (every 5 movements gives an apple)
        if abs(dx) + abs(dy) > 0:
            state['score'] += 1
        
        return jsonify({
            "game_id": game_id,
            "state": state
        })

@app.route('/game/<game_id>', methods=['DELETE'])
def end_game(game_id):
    if game_id in games:
        del games[game_id]
        return jsonify({"message": f"Game {game_id} ended"})
    return jsonify({"error": f"Game {game_id} not found"}), 404

if __name__ == '__main__':
    app.run(host='0.0.0.0', port=8000)
