# Relay for internet races

`relay.py` connects two players by a 4-letter code and passes their packets along. Plain Python 3.9+, nothing to install, nothing stored.

- Try it: `python3 server/relay.py`, then start the game with `RR_RELAY=ws://127.0.0.1:47620` set.
- On a server: run it as a service on `127.0.0.1:47620` and let nginx add `wss://`:

```nginx
location /rager/relay {
    proxy_pass http://127.0.0.1:47620;
    proxy_http_version 1.1;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_read_timeout 700s;
}
```

- Then check `SITE` in `scripts/duel.gd`, set `ONLINE_READY` to `true` and rebuild. The game dials `wss://SITE/relay`. ONLINE appears in the game.

Limits: 500 waiting codes, 1200 connections, 150 packets a second per player, 2 KB per packet.
