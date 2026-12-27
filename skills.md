# Project Skills & Reference Patterns

## Skill 1: Audit Active Docker Mounts Before Cleanup
- Find HAProxy container: `CONTAINER=$(docker ps --format '{{.Names}}' | grep -i haproxy | head -n1)`
- Check exact mounted host files: `docker inspect -f '{{range .Mounts}}{{.Source}} -> {{.Destination}}{{"\n"}}{{end}}' "$CONTAINER"`
- Check active Lua files referenced in config: `grep -E '^\s*lua-load' ./haproxy.cfg`
- Only delete `.yml`/`.yaml`/`.lua`/`.bak` files that are **not** referenced in `haproxy.cfg` or active Docker mounts.

## Skill 2: HAProxy Container Reload & Syntax Check
- Validate config inside container: `docker exec "$CONTAINER" haproxy -c -f /usr/local/etc/haproxy/haproxy.cfg`
- Reload cleanly: `docker kill -s HUP "$CONTAINER" || docker compose up -d`

## Skill 3: Pure-Lua Base64 Decoder (For `401 WWW-Authenticate`)
```lua
local b64chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
local function decode_base64(data)
    data = data:gsub('[^'..b64chars..'=]', '')
    return (data:gsub('.', function(x)
        if x == '=' then return '' end
        local r, f = '', (b64chars:find(x) - 1)
        for i = 6, 1, -1 do r = r .. (f % 2^i - f % 2^(i - 1) > 0 and '1' or '0') end
        return r
    end):gsub('%d%d%d?%d?%d?%d?%d?%d?', function(x)
        if #x ~= 8 then return '' end
        local c = 0
        for i = 1, 8 do c = c + (x:sub(i, i) == '1' and 2^(8 - i) or 0) end
        return string.char(c)
    end))
end
```

## Skill 4: Live Verification via `curl` (Using `/tmp` Only)
- Check `/status` without cookies: `curl -s -i "$BASE_URL/status"`
- Start & capture cookies in `/tmp`: `curl -s -i -c /tmp/cookies.txt "$BASE_URL/start"`
- Test `Referer` route: `curl -s -i -b /tmp/cookies.txt -e "$BASE_URL/altar" "$BASE_URL/vault"`
- Test `401` Basic Auth gate: `curl -s -i -b /tmp/cookies.txt -u "player:secret" "$BASE_URL/gate"`

