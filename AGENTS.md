# Agent Instructions

## Context & File Hygiene
- **Read Small Slices:** Never print entire large files or full `docker logs`. Use `tail -n 30`, `grep -n`, or `sed -n 'start,endp'`.
- **No Duplicate Files:** Keep a single `./haproxy.cfg` and single `./docker-compose.yml`. Do not create `lua.d/`, backups, or `./cookies.txt` (use `/tmp/cookies.txt`).
- **Keep `state.md` Short:** Only check `[x]` and update `Next Action`—never paste logs or code blocks into `state.md`.

## HAProxy 3.5 & Lua Rules
- **Service Wiring:** `http-request use-service lua.<name>` in `./haproxy.cfg` must match `core.register_service("<name>", "http", ...)` in Lua.
- **Applet Order:** Call `applet:set_status(...)` and `applet:add_header(...)` **before** `applet:start_response()`, and set `Content-Length` to `tostring(#body)`.
- **Zero JS & `/status`:** Never emit `<script>`. `GET /status` must always return `200 OK`, `Cache-Control: no-store`, and `X-*` headers without redirecting.
- **Verify Live:** Validate with `haproxy -c -f`, restart/reload container, and test with `curl -s -i` before marking `[x]`.

