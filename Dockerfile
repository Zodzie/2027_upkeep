FROM haproxy:2.8-alpine

WORKDIR /home/test

COPY lua.d/init.lua /usr/local/etc/haproxy/lua.d/
COPY lua-header-game.lua /usr/local/etc/haproxy/lua.d/game.d/
COPY init.lua /usr/local/etc/haproxy/lua.d/dungeon.d/

CMD ["haproxy", "-f", "/home/test/haproxy.cfg"]
