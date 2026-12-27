# Project State: HAProxy 3.5 Lua HTTP-Header Game

## Goal
Zero-JS, browser-playable adventure game in a single `./haproxy.cfg` and Lua service (`core.register_service(..., "http", ...)`), driven by HTTP headers (`Set-Cookie`, `Location`, `Refresh`, `WWW-Authenticate`, `Referer`, `Content-Disposition`, `Clear-Site-Data`, `X-*`) and stick-tables, with an always-loadable `200 OK` `/status` page.

## Hard Rules
- **Single Config:** Keep all HAProxy config in `./haproxy.cfg` (no `lua.d/` directories, no duplicate compose files).
- **Zero JS:** No `<script>` tags or inline JS handlers.
- **Context Safety:** Never `cat` entire large Lua files or long logs—use `tail -n 30` or `sed -n '1,80p'` to read targeted line ranges.

## Tasks
- [ ] **1. Fix HAProxy 3.5 Container Crash Loop:** Check `docker logs --tail 30 <container>`, fix deprecated directives in `./haproxy.cfg` (ensure `http-request use-service lua.<service_name>` matches `core.register_service` in Lua), validate with `haproxy -c -f`, and confirm container stays `Up`.
- [ ] **2. Verify `/status` & Core Routes:** Test `/`, `/status`, and game routes with `curl -s -i` to confirm `200 OK` on `/status`, `Cache-Control: no-store`, `X-*` headers, and zero `<script>` tags.
- [ ] **3. Final Cleanup:** Ensure no stray `.bak`, duplicate compose files, or `./cookies.txt` remain in `./`.

## Next Action
Run `docker ps` and `docker logs --tail 30` on the HAProxy container to identify and fix the exact HAProxy 3.5 config error in `./haproxy.cfg`.

