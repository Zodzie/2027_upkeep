# HAProxy Lua Dodger Game

A simple browser-based dodging game implemented using HAProxy with Lua scripting.

## Architecture

- **HAProxy** running in a container with Lua support
- **Lua Socket** library for network operations (optional)
- **TCP Request Content Use-Service**: Handles game state management

## Files

- `docker-compose.yml` - Container configuration
- `haproxy.cfg` - HAProxy configuration
- `lua.d/dodger.lua` - Main game logic
- `lua.d/health.lua` - Health check handler

## How to Run

```bash
# Build and start the container
docker-compose up -d --build

# Check health
curl http://localhost/health

# Start a new game
curl "http://localhost/game/start"

# Get game status for active games
curl "http://localhost/game/status"

# Send movement command (POST)
curl -X POST -d "RIGHT" http://localhost/game/move
```

## Game API

### Endpoints

| Path | Method | Description |
|------|--------|-------------|
| `/health` | GET | Health check |
| `/game/start` | GET/POST | Initialize new game |
| `/game/{id}/status` | GET | Get current game state |
| `/game/{id}/move` | POST | Process player movement |

### Game Commands

- **Movement**: `LEFT`, `RIGHT`, `UP`, `DOWN` (direction string)
- **Actions**: Avoid obstacles, survive, maximize score

## Validation

To validate changes:

```bash
# Rebuild and restart container
docker-compose down
docker-compose up -d

# Test health endpoint
curl http://localhost/health
```
