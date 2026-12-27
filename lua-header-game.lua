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

function M.handle_request(path, headers)
    local method = headers["request.method"] or "GET"
    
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
    
    -- Handle root path - redirect to start
    if path == "/" or path == "" then
        local body = M.rooms.start.body:format(M.state.hp, M.state.room_name, M.state.current_room)
        body = body:gsub("<span class=\"hp\" data-hp=\"%d\">", "<span style=\"color:red;font-weight:bold;\">")
        body = body:gsub("</span>", "</span><br>")
        
        return M.respond(200, body, headers)
    end
    
    -- Handle /health
    if path == "/health" then
        return M.respond(200, '{"status":"healthy"}', headers)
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
        return M.respond(200, debug.dump(M.state), headers)
    end
    
    -- Rooms listing
    if path == "/rooms" or query == "rooms" then
        local room_names = {}
        for name, room in pairs(M.rooms) do
            room_names[#room_names + 1] = name .. ": " .. (room.headers["X-Whisper"] or "")
        end
        return M.respond(200, [[<html><body>Available Rooms:<br>%s</body></html>]], 
                         table.concat(room_names, "<br>")), headers
    end
    
    -- Help endpoint
    if path == "/help" then
        return M.respond(200, [[<html><body>Commands:<ul><li>GET /start - Start game</li><li>GET /rooms - List rooms</li><li>POST /enter &lt;room&gt; - Enter room</li><li>GET /debug - Debug state</li></ul></body></html>]], headers)
    end
    
    -- Vault (final destination)
    if path == "/exit" or query == "exit" then
        local body = M.rooms.vault.body
        return M.respond(200, body, headers)
    end
    
    -- Default response
    local body = M.rooms.start.body:format(M.state.hp, M.state.room_name, M.state.current_room)
    body = body:gsub("<span class=\"hp\" data-hp=\"%d\">", "<span style=\"color:red;font-weight:bold;\">")
    
    return M.respond(200, body, headers)
end

function M.handle_post_request(path, headers)
    -- Decode POST body
    local content_type = headers["content-type"] or ""
    local body = ""
    
    if string.find(content_type, "application/x-www-form-urlencoded") then
        -- Basic form parsing (very simple - doesn't handle complex queries)
        local post_body = ""
        if headers["content-length"] then
            local len = tonumber(headers["content-length"])
            post_body = string.sub(headers["body"], 1, len)
        end
        
        if post_body:find("username=") and post_body:find("pass=") then
            -- Parse username and password
            local username = ""
            local pass = ""
            
            -- Simple parsing for urlencoded data
            local function parse_key_val(str, key)
                local prefix = key .. "="
                local idx = string.find(str, prefix)
                if idx then
                    return string.sub(str, idx + #prefix), string.sub(str, idx + 1)
                end
            end
            
            local rest = post_body
            
            -- Extract username
            local user_part = parse_key_val(rest, "username")
            if user_part then
                local val = string.match(user_part[2], "^([^&]*)")
                username = M.decode_base64(val) or val
            end
            
            rest = ""
            local pass_part = parse_key_val(rest, "pass")
            if pass_part then
                local val = string.match(pass_part[2], "^([^&]*)")
                pass = M.decode_base64(val) or val
            end
            
            -- Authentication check for locked_room
            if path == "/enter" or query == "enter" or (path:find("/enter/") and path == path:gsub("/enter/[^/]+", "")) then
                local room_name = path:gsub("/enter/", ""):gsub("?$", "")
                
                if not room_name then return M.respond(400, [[<html><body>Bad request</body></html>]], headers) end
                
                -- Verify credentials
                if username == "admin" and pass == "correctpassword" then
                    -- Success - move to next room
                    if room_name == "locked_room" then
                        M.state.current_room = "vault"
                        local body = M.rooms.vault.body
                        return M.respond(200, body, headers)
                    else
                        return M.respond(403, [[<html><body>Room not accessible</body></html>]], headers)
                    end
                else
                    -- Failed authentication - simulate damage
                    M.state.hp = math.max(0, M.state.hp - 1)
                    local body = M.rooms.locked_room.body
                    return M.respond(401, body:format(M.state.hp), headers)
                end
            end
            
            -- Altar endpoint check
            if path == "/exit" or query == "exit" then
                if username == "admin" and pass == "correctpassword" then
                    local body = M.rooms.exit.body
                    return M.respond(200, body, headers)
                else
                    return M.respond(403, [[<html><body>Authentication required</body></html>]], headers)
                end
            end
            
            -- Default POST response
            return M.respond(200, [[<html><body>POST processed</body></html>]], headers)
        end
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
                    return tostring(v[1] or v.value or "")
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

    local len = tonumber(content_length) or 0
    if method == "POST" and len > 0 then
        local ok, data = pcall(function() return applet:receive(len) end)
        if ok and data then headers["body"] = data end
    end

    local status, body, resp_headers = M.handle_request(path, headers)
    body = body or ""

    applet:set_status(status or 200)
    applet:add_header("Content-Type", "text/html; charset=utf-8")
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
