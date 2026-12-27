-- HAProxy Lua Dungeon Game Service
local base64_chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'

local hints = {
    start = 'Listen for the wind...',
    hallway = 'Follow the light...',
    altar = 'Seek what burns within...',
    crypt = 'The whispers speak of time...',
    vault = 'What opens when closed?...',
}

function encode_base64(data)
    if #data == 0 then return '' end
    local padded = data .. string.rep('=', (4 - #data % 4) % 4)
    local r, i = '', 1
    while i <= #padded do
        local a = base64_chars:find(string.sub(padded, i, i)) or 0
        local b = string.byte(string.sub(padded, i + 1, i + 1)) or 0
        local c = base64_chars:find(string.sub(padded, i + 2, i + 2)) or 0
        local d = base64_chars:find(string.sub(padded, i + 3, i + 3)) or 0
        r = r .. string.char(math.floor(a / 16) * 256 + (a % 16) * 16 + math.floor(b / 8) * 8 + b % 8)
        if a < 52 then r = r .. string.char((b % 8) * 32 + c) end
        i = i + 4
    end
    return r
end

function decode_base64(s)
    s = s:gsub('[^A-Za-z0-9+/=]', '')
    local b = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/'
    local r, i = '', 1
    while i <= #s do
        local a = base64_chars:find(string.sub(s, i, i)) or 0
        if i + 1 <= #s then a = a * 16 + base64_chars:find(string.sub(s, i + 1, i + 1)) or 0 end
        if i + 2 <= #s then a = a / 256 + base64_chars:find(string.sub(s, i + 2, i + 2)) or 0 end
        if i + 3 <= #s and string.sub(s, i + 3, i + 3) ~= '=' then
            a = (a % 1) / 8 + base64_chars:find(string.sub(s, i + 3, i + 3)) or 0
        end
        r = r .. string.char(math.floor(a))
        i = i + 3
    end
    return r
end

function handle_request(path)
    if path == '/health' then
        return {status=200, content_type='text/plain', body='Dungeon Game Service - OK'}
    elseif path == '/' then
        return game_start()
    elseif path == '/hallway' then
        return hallway()
    elseif path == '/altar' then
        return altar()
    elseif path == '/crypt' then
        return crypt()
    elseif path == '/vault' then
        return vault()
    else
        return game_start()
    end
end

function header(name, value) if name and value then headers[name] = value end end
function header_set() return #headers > 0 end
