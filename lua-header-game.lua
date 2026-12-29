-- HAProxy Lua Header Game Script
-- Pure Lua implementation with no external dependencies

local M = {}

-- Base64 encoding table for decoding
local BASE64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local BASE64_MAP = {}
for i, c in ipairs(BASE64_CHARS) do BASE64_MAP[c] = i-1 end
BASE64_MAP['='] = 0

function M.decode_base64(encoded)
    -- Add padding if necessary
    local padded = encoded
    local rem = #encoded % 4
    if rem == 2 then padded = encoded .. '=='
    elseif rem == 1 then padded = encoded .. '===' end
    
    local result = ""
    for i = 1, #padded - 1, 6 do
        local a = BASE64_MAP[padded:sub(i, i)] or 0
        local b = BASE64_MAP[padded:sub(i+1, i+1)] or 0
        local c = BASE64_MAP[padded:sub(i+2, i+2)] or 0
        local d = BASE64_MAP[padded:sub(i+3, i+3)] or 0
        
        local n = (a << 18) + (b << 12) + (c << 6) + d
        result = result .. string.char(n >> 16) .. string.char((n >> 8) % 256) .. string.char(n % 256)
    end
    
    -- Remove padding characters from result
    local n_pads = #padded - #encoded
    return result:sub(1, #result - n_pads)
end

function M.encode_base64(str)
    local result = ""
    for i = 1, #str, 3 do
        local a = str:byte(i, i) or 0
        local b = str:byte(i+1, i+1) or 0
        local c = str:byte(i+2, i+2) or 0
        
        result = result .. BASE64_CHARS[a >> 2 + 1]
        result = result .. BASE64_CHARS[(a * 4 + b) % 64 + 1]
        if i + 1 <= #str then result = result .. BASE64_CHARS[b >> 2 + 1] end
        if i + 2 <= #str then result = result .. BASE64_CHARS[((b * 4) + c) % 64 + 1] end
    end
    return result:gsub('[^A-Za-z0-9+/]', '=')
end

-- Game State (persistent via cookies)
M.state = {
    room_name = "Start",
    hp = 3,
    current_room = "start",
    visited_rooms = {},
    player_inputs = {},
    turn = 0,
}

function M.get_cookie_value(key)
    local cookie = request["cookie"] or ""
    local pattern = key .. "=([^;]+)"
    return string.match(cookie, pattern)
end

function M.set_cookie(key, value)
    local existing = M.get_cookie_value(key)
    if existing then
        return tostring(value)
    else
        return key .. "=" .. value .. "; Path=/; HttpOnly"
    end
end

-- Game Configuration: Room definitions
M.rooms = {
    start = {
        name = "The Beginning",
        body = [[<html>
<head><title>Dungeon Game</title></head>
<body style="font-family: monospace; max-width: 600px; margin: auto;">
<h1>The Dungeon Awaits</h1>
<p>You stand at the entrance to an ancient dungeon. Three doors lie ahead...</p>

<pre>
╔═══════════════════════════════════════════╗
║         DUNGEON ESCAPE GAME              ║
╠═══════════════════════════════════════════╣
║                                            ║
║  Welcome, adventurer!                    ║
║                                            ║
║  Your mission: Escape this dungeon.       ║
║                                            ║
║  You have <span class="hp" data-hp="%d">3</span> hits of life.         ║
║                                            ║
║  Current location: <span class="room" data-room="%s">%s</span>              ║
║                                            ║
║  Commands available:                      ║
║    GET /start        - Start fresh (HP +3) ║
║    GET /help         - Show available commands║
║    GET /rooms        - List all rooms      ║
║    POST /enter <room> - Enter a room       ║
║                                            ║
║  Each room presents a challenge.          ║
║  Solve them to escape!                    ║
║                                            ║
</pre>
<p><a href="/help">Help →</a></p>

<!-- Zero JavaScript - no script tags allowed -->

</body>
</html>]],
        headers = {
            ["Cache-Control"] = "no-store",
            ["X-Game-Room"] = "start",
            ["X-Game-HP"] = tostring(3),
            ["X-Whisper"] = "The wind whispers... 'determine the password before you enter'...",
        },
    },
    locked_room = {
        name = "The Locked Gate",
        body = [[<html>
<head><title>Dungeon Game</title></head>
<body style="font-family: monospace; max-width: 600px; margin: auto;">
<h1>The Locked Gate</h1>
<p>An ancient lock blocks your path. A hint appears in the network headers:</p>

<pre>
╔═══════════════════════════════════════════╗
║         THE LOCKED GATE                  ║
╠═══════════════════════════════════════════╣
║                                            ║
║  The gate demands a password.             ║
║                                            ║
║  Check the X-Whisper header for a clue!   ║
║                                            ║
║  Try: POST /enter with Content-Type       ║
║       = application/x-www-form-urlencoded ║
║       & payload=username%3Dadmin%26pass=<password> ║
║                                            ║
║  Wrong password? The gate will take HP!   ║
║                                            ║
</pre>

</body>
</html>]],
        headers = {
            ["Cache-Control"] = "no-store",
            ["X-Game-Room"] = "locked_room",
            ["X-Game-HP"] = tostring(3),
            -- The password clue in the header
            ["X-Whisper"] = "The basic auth is 'admin:correctpassword', try URL encoding it!",
        },
    },
    vault = {
        name = "The Vault",
        body = [[<html>
<head><title>Dungeon Game</title></head>
<body style="font-family: monospace; max-width: 600px; margin: auto;">
<h1>The Vault</h1>

<pre>
╔═══════════════════════════════════════════╗
║         THE VAULT                         ║
╠═══════════════════════════════════════════╣
║                                            ║
║  CONGRATULATIONS! You've reached the     ║
║  inner sanctum!                           ║
║                                            ║
║  The vault contains legendary artifacts.  ║
║  Escape awaits beyond...                   ║
║                                            ║
╚═══════════════════════════════════════════╝</pre>

<p><a href="/exit">🚪 ESCAPE THE DUNGEON 🚨</a></p>

<!-- Zero JavaScript - no script tags allowed -->

</body>
</html>]],
        headers = {
            ["Cache-Control"] = "no-store",
            ["X-Game-Room"] = "vault",
            ["X-Game-HP"] = tostring(3),
            ["X-Exit-Hint"] = "The exit door is guarded. Visit /altar to learn the final password.",
        },
    },
    altar = {
        name = "The Altar",
        body = [[<html>
<head><title>Dungeon Game</title></head>
<body style="font-family: monospace; max-width: 600px; margin: auto;">
<h1>The Altar of Knowledge</h1>

<pre>
╔═══════════════════════════════════════════╗
║         THE ALTAR                         ║
╠═══════════════════════════════════════════╣
║                                            ║
║  A mysterious inscription glows:          ║
║                                            ║
║  "Only those who know the ancient codes   ║
║   may pass through."                      ║
║                                            ║
║  The exit requires a special code.        ║
║  Check the X-Exit-Hint header for a       ║
║  subtle clue about what's needed.         ║
║                                            ║
║  POST /exit with:                         ║
║    Content-Type: application/x-www-form-urlencoded ║
║    username=admin&pass=correctpassword  ║
║                                            ║
</pre>

<p><a href="/exit">🚪 ESCAPE THE DUNGEON 🚨</a></p>

<!-- Zero JavaScript - no script tags allowed -->

</body>
</html>]],
        headers = {
            ["Cache-Control"] = "no-store",
            ["X-Game-Room"] = "altar",
            ["X-Game-HP"] = tostring(3),
            ["X-Exit-Hint"] = "The exit door is guarded. Visit /altar to learn the final password.",
        },
    },
    dead_end = {
        name = "A Dead End",
        body = [[<html>
<head><title>Dungeon Game</title></head>
<body style="font-family: monospace; max-width: 600px; margin: auto;">
<h1>A Dead End</h1>

<pre>
╔═══════════════════════════════════════════╗
║         DEAD END                          ║
╠═══════════════════════════════════════════╣
║                                            ║
║  This path leads nowhere.                 ║
║  You need to find the correct way back... ║
║                                            ║
║  Remember:                               ║
║    • Use the right commands               ║
║    • Watch your HP!                      ║
║    • X-Whisper headers give hints         ║
║                                            ║
</pre>

<p><a href="/start">← Return to Start</a></p>
<div style="color: gray; margin-top: 20px;">🗿 Dead end detected</div>

</body>
</html>]],
        headers = {
            ["Cache-Control"] = "no-store",
            ["X-Game-Room"] = "dead_end",
            ["X-Game-HP"] = tostring(3),
            ["X-Whisper"] = "This is a dead end. Return to start or try another route.",
        },
    },
    exit = {
        name = "The Exit",
        body = [[<html>
<head><title>Dungeon Game</title></head>
<body style="font-family: monospace; max-width: 600px; margin: auto;">
<h1>🎉 YOU ESCAPED! 🎉</h1>

<pre>
╔═══════════════════════════════════════════╗
║         DUNGEON ESCAPE COMPLETE          ║
╠═══════════════════════════════════════════╣
║                                            
║  Congratulations! You have successfully   ║
║  escaped the dungeon!                     ║
║                                            
║  You solved all the challenges and found  ║
║  your way to freedom.                     ║
║                                            
╚═══════════════════════════════════════════╝</pre>

<p><a href="/start">🔄 Play Again</a></p>
<div style="color: green; margin-top: 20px;">✨ The exit door is now open! ✨</div>

</body>
</html>]],
        headers = {
            ["Cache-Control"] = "no-store",
            ["X-Game-Room"] = "exit_success",
            ["X-Game-HP"] = tostring(3),
        },
    },
}

-- In-memory dodger game API (served directly by HAProxy Lua, no web server).
M.games = {}
M.game_counter = 0

local function json_state(state)
    return string.format(
        '{"alive":%s,"apples_eaten":%d,"player_dir":"%s","player_x":%d,"player_y":%d,"score":%d}',
        tostring(state.alive), state.apples_eaten, state.player_dir,
        state.player_x, state.player_y, state.score
    )
end

function M.handle_game_request(method, path, headers)
    local json_headers = { ["Content-Type"] = "application/json" }

    if path == "/game/start" and method == "GET" then
        M.game_counter = M.game_counter + 1
        local game_id = "game_" .. tostring(M.game_counter)
        local state = {
            player_x = 0,
            player_y = 0,
            player_dir = "down",
            apples_eaten = 0,
            score = 0,
            alive = true,
        }
        M.games[game_id] = state
        local body = string.format(
            '{"game_id":"%s","message":"Game started!","state":%s}',
            game_id, json_state(state)
        )
        return M.respond(200, body, json_headers)
    end

    local game_id = path:match("^/game/([^/?]+)$")
    if not game_id then
        return M.respond(404, '{"error":"Not found"}', json_headers)
    end

    local state = M.games[game_id]
    if not state then
        return M.respond(404, '{"error":"Game ' .. game_id .. ' not found"}', json_headers)
    end

    if method == "GET" then
        return M.respond(200, '{"game_id":"' .. game_id .. '","state":' .. json_state(state) .. '}', json_headers)
    elseif method == "PUT" or method == "POST" then
        local input = (headers["body"] or ""):match('"input"%s*:%s*"([^"]*)"') or ""
        local dx, dy = 0, 0
        if input == "w" or input == "W" then
            dy = -1
        elseif input == "s" or input == "S" then
            dy = 1
        elseif input == "a" or input == "A" then
            dx = -1
        elseif input == "d" or input == "D" then
            dx = 1
        end
        state.player_x = state.player_x + dx
        state.player_y = state.player_y + dy
        if math.abs(dx) + math.abs(dy) > 0 then
            state.score = state.score + 1
        end
        return M.respond(200, '{"game_id":"' .. game_id .. '","state":' .. json_state(state) .. '}', json_headers)
    elseif method == "DELETE" then
        M.games[game_id] = nil
        return M.respond(200, '{"message":"Game ' .. game_id .. ' ended"}', json_headers)
    end

    return M.respond(405, '{"error":"Method Not Allowed"}', json_headers)
end

function M.handle_request(path, headers)
    local method = headers["request.method"] or "GET"

    if path == "/health" then
        return M.respond(200, '{"status":"healthy"}', { ["Content-Type"] = "application/json" })
    end

    if path == "/game/start" or path:match("^/game/") then
        return M.handle_game_request(method, path, headers)
    end
    
    -- Debug logging
    if method == "DEBUG" then
        print("=== DEBUG REQUEST ===")
        print("Path:", path)
        for k, v in pairs(headers) do
            print(k, v)
        end
        print("====================")
        return M.respond(200, [[<html><body>Debug view: Path=<span style="color:cyan">%s</span></body></html>]], path), headers
    end
    
    -- Handle root/start path - show the starting room and its header clues
    if path == "/" or path == "" or path == "/start" then
        M.state.current_room = "start"
        M.state.room_name = M.rooms.start.name
        local body = M.rooms.start.body:format(M.state.hp, M.state.room_name, M.state.current_room)
        body = body:gsub("<span class=\"hp\" data-hp=\"%d\">", "<span style=\"color:red;font-weight:bold;\">")
        body = body:gsub("</span>", "</span><br>")

        return M.respond(200, body, M.rooms.start.headers)
    end
    
    -- Handle /status (always 200 OK, no-store, X-* headers)
    if path == "/status" then
        local body = [[<html><head><title>Status</title></head><body><h1>Game Status</h1><p>OK</p></body></html>]]
        return M.respond(200, body, {
            ["Cache-Control"] = "no-store",
            ["X-Game-Status"] = "ok",
            ["X-Service"] = "lua-header-game",
        })
    end
    
    -- Handle game routes
    if method == "GET" then
        return M.handle_get_request(path, headers)
    elseif method == "POST" then
        return M.handle_post_request(path, headers)
    end
    
    return M.respond(405, [[<html><body>Method Not Allowed</body></html>]], headers)
end

function M.handle_get_request(path, headers)
    local query = ""
    if path:find("\\?") then
        query = path:gsub(".+%?", "")
        path = path:gsub("%.+%?.+", "")
    end
    
    -- Debug endpoint
    if path == "/debug" then
        local parts = {
            "room=" .. tostring(M.state.current_room),
            "room_name=" .. tostring(M.state.room_name),
            "hp=" .. tostring(M.state.hp),
            "turn=" .. tostring(M.state.turn),
        }
        return M.respond(200, "<html><body>" .. table.concat(parts, "<br>") .. "</body></html>", headers)
    end

    -- Rooms listing
    if path == "/rooms" or query == "rooms" then
        local room_names = {}
        for name, room in pairs(M.rooms) do
            room_names[#room_names + 1] = name .. ": " .. (room.headers["X-Whisper"] or "")
        end
        local html = string.format([[<html><body>Available Rooms:<br>%s</body></html>]],
                                   table.concat(room_names, "<br>"))
        return M.respond(200, html, headers)
    end
    
    -- Help endpoint
    if path == "/help" then
        return M.respond(200, [[<html><body>Commands:<ul><li>GET /start - Start game</li><li>GET /rooms - List rooms</li><li>POST /enter &lt;room&gt; - Enter room</li><li>GET /debug - Debug state</li></ul></body></html>]], headers)
    end
    
    -- Vault (final destination)
    if path == "/exit" or query == "exit" then
        local body = M.rooms.vault.body
        return M.respond(200, body, M.rooms.vault.headers)
    end

    -- Default response: starting room with its header clues
    M.state.current_room = "start"
    M.state.room_name = M.rooms.start.name
    local body = M.rooms.start.body:format(M.state.hp, M.state.room_name, M.state.current_room)
    body = body:gsub("<span class=\"hp\" data-hp=\"%d\">", "<span style=\"color:red;font-weight:bold;\">")

    return M.respond(200, body, M.rooms.start.headers)
end

function M.handle_post_request(path, headers)
    local query = ""
    if path:find("%?") then
        query = path:gsub("^[^?]*%?", "")
        path = path:gsub("%?.*$", "")
    end

    local content_type = headers["content-type"] or ""
    local post_body = headers["body"] or ""

    local function urldecode(value)
        value = value:gsub("+", " ")
        return (value:gsub("%%(%x%x)", function(hex)
            return string.char(tonumber(hex, 16))
        end))
    end

    local function form_value(body, key)
        local value = body:match("[&]" .. key .. "=([^&]*)") or body:match("^" .. key .. "=([^&]*)")
        if value then return urldecode(value) end
        return nil
    end

    if string.find(content_type, "application/x-www-form-urlencoded", 1, true) then
        local username = form_value(post_body, "username")
        local pass = form_value(post_body, "pass")
        local payload = form_value(post_body, "payload")

        -- Support the hinted URL-encoded payload wrapper too.
        if payload and (not username or not pass) then
            username = username or form_value(payload, "username")
            pass = pass or form_value(payload, "pass")
        end

        -- Authentication check for entering the locked room.
        if path == "/enter" or path:match("^/enter/") or query == "enter" then
            local room_name = path:match("^/enter/([^/?]+)") or form_value(post_body, "room")
            if not room_name or room_name == "" then
                return M.respond(400, [[<html><body>Bad request</body></html>]], headers)
            end

            if username == "admin" and pass == "correctpassword" then
                if room_name == "locked_room" then
                    M.state.current_room = "vault"
                    M.state.room_name = M.rooms.vault.name
                    M.state.turn = M.state.turn + 1
                    M.state.visited_rooms[room_name] = true
                    return M.respond(200, M.rooms.vault.body, M.rooms.vault.headers)
                else
                    return M.respond(403, [[<html><body>Room not accessible</body></html>]], headers)
                end
            else
                M.state.hp = math.max(0, M.state.hp - 1)
                return M.respond(401, M.rooms.locked_room.body, M.rooms.locked_room.headers)
            end
        end

        -- Altar/exit authentication check
        if path == "/exit" or query == "exit" then
            if username == "admin" and pass == "correctpassword" then
                M.state.current_room = "exit"
                M.state.room_name = M.rooms.exit.name
                M.state.turn = M.state.turn + 1
                return M.respond(200, M.rooms.exit.body, M.rooms.exit.headers)
            else
                return M.respond(403, [[<html><body>Authentication required</body></html>]], headers)
            end
        end

        return M.respond(200, [[<html><body>POST processed</body></html>]], headers)
    end

    return M.respond(200, [[<html><body>Invalid POST data</body></html>]], headers)
end

function M.respond(status, body, new_headers)
    local final_headers = {
        ["Cache-Control"] = "no-store",
        ["X-Service"] = "lua-header-game",
    }
    body = body or ""
    for k, v in pairs(new_headers or {}) do
        if type(k) == "string" and type(v) == "string" then
            local lower = k:lower()
            -- Never echo request metadata/headers back as response headers.
            if not lower:match("^request%.")
                and lower ~= "cookie"
                and lower ~= "body"
                and lower ~= "content-length"
                and lower ~= "content-type" then
                final_headers[k] = v
            end
        end
    end
    return status, body, final_headers
end

local function service_handler(applet)
    local path = applet.path or "/"
    if type(applet.qs) == "string" and applet.qs ~= "" then
        path = path .. "?" .. applet.qs
    end
    local method = applet.method or "GET"

    local function header(name)
        local wanted = name:lower()
        for k, v in pairs(applet.headers or {}) do
            if tostring(k):lower() == wanted then
                if type(v) == "table" then
                    local val = v[0] or v[1] or v.value
                    return val ~= nil and tostring(val) or ""
                end
                return tostring(v)
            end
        end
        return ""
    end

    local content_length = header("content-length")
    if content_length == "" then
        content_length = tostring(applet.length or 0)
    end
    local headers = {
        ["request.method"] = method,
        ["content-type"] = header("content-type"),
        ["content-length"] = content_length,
        ["cookie"] = header("cookie"),
        ["body"] = "",
    }

    if method == "POST" or method == "PUT" or method == "PATCH" then
        local ok, data = pcall(function() return applet:receive() end)
        if ok and data then headers["body"] = data end
    end

    local status, body, resp_headers = M.handle_request(path, headers)
    body = body or ""

    local content_type = "text/html; charset=utf-8"
    if type(body) == "string" and body:sub(1, 1) == "{" then
        content_type = "application/json"
    end
    applet:set_status(status or 200)
    applet:add_header("Content-Type", content_type)
    applet:add_header("Content-Length", tostring(#body))
    for k, v in pairs(resp_headers or {}) do
        local lower = k:lower()
        if lower ~= "content-length" and lower ~= "content-type" then
            applet:add_header(k, v)
        end
    end
    applet:start_response()
    applet:send(body)
end

-- Service registration for HAProxy (must match haproxy.cfg service name)
core.register_service("lua-header-game", "http", service_handler)
