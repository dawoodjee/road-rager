# Relay for internet races

`relay.py` connects two to five players by a 4-letter code (or two who look for anyone) and passes their packets along. What the games say to it is at the top of the file. Plain Python 3.9+, nothing to install, nothing stored.

- Try it: `python3 server/relay.py`, then start the game with `RR_RELAY=ws://127.0.0.1:47620` set.
- On a server: run it as a service on `127.0.0.1:47620` and let nginx add `wss://`:

```nginx
location /games/rager/play/relay {
    proxy_pass http://127.0.0.1:47620;
    proxy_http_version 1.1;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    proxy_read_timeout 700s;
}
```

- The game dials `wss://SITE/relay` (`SITE` in `scripts/duel.gd`). `ONLINE_READY := false` hides ONLINE.
- Whole races through the live relay: `tests/live_race.gd`.

Limits: 500 waiting codes, 1200 connections, 150 packets a second per player, 2 KB per packet.

## The web pages

`web/landing/` is the landing page. The playable game is whatever Godot exports to `builds/web/`. Copy them to the server as `/var/www/games/rager/` and `/var/www/games/rager/play/`. The landing page links to `play/`, so the game must stay inside it, then:

```nginx
# The slash matters: without it the pages cannot find their own files.
location = /games/rager { return 301 /games/rager/; }
location = /games/rager/play { return 301 /games/rager/play/; }
location /games/rager/ { alias /var/www/games/rager/; }
location /games/rager/play/ { alias /var/www/games/rager/play/; add_header Cache-Control "no-cache"; }
```

Turn on gzip for `application/wasm`: it cuts the first load from about 34 MB to 11 MB.

Put the relay block above first. It must be served over https, or phones will not install the game to the home screen.

The loading screen is ours: in the Web export preset, set the custom HTML shell to `res://web/shell.html`. The truck moves as the download arrives. The still picture for phones is `icons/splash.png`.
