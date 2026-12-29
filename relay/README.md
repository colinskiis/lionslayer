# Lion Slayer room relay

One Node process connects a host and up to three guests. The host runs the game. The relay routes opaque packets between each guest and the host. Nearby Mac and Wi-Fi LAN work independently of this service.

## Run locally

Use Node.js 22 or later and npm. Tests also use OpenSSL with `req -addext` to generate a temporary localhost certificate.

```sh
cd relay
npm ci --ignore-scripts
npm test
npm start
```

In another terminal, `curl -fsS http://127.0.0.1:8787/healthz` should print `ok`. Set **Online** to `ws://127.0.0.1:8787/v1` in each local game, or set `LS_RELAY_URL` in the game's environment. Host a room, then join from another instance using the same game build and the host's private code. The game allows plain WebSocket connections only on loopback.

The test suite opens real loopback sockets. It includes 240 short sessions of two to four seats, forced disconnects, resumption, replay, capacity checks and local TLS termination. It does not require an account, paid service or public DNS. These tests exercise the transport. Gameplay campaigns and separate internet connections need their own checks.

## Deploy on an approved server

Use one long-running process. All players and reconnects must reach the same process. All rooms, tokens and unacknowledged messages live in memory. A relay restart ends all rooms. Schedule updates between sessions. After a restart, use the game's saved checkpoint in a new room.

1. Copy `server.mjs`, `package.json` and `package-lock.json` to the server. Install Node and run `npm ci --omit=dev --ignore-scripts` there. Run the service as an unprivileged OS user under a supervisor. For example, this systemd unit assumes Node at `/usr/bin/node`, the relay in `/opt/lion-slayer-relay` and a dedicated user named `lionslayer`.

   ```ini
   [Unit]
   Description=Lion Slayer relay
   After=network.target

   [Service]
   User=lionslayer
   WorkingDirectory=/opt/lion-slayer-relay
   Environment=TRUST_PROXY=1
   ExecStart=/usr/bin/node server.mjs
   Restart=on-failure
   RestartSec=3
   NoNewPrivileges=true
   ProtectSystem=strict
   ProtectHome=true
   PrivateTmp=true

   [Install]
   WantedBy=multi-user.target
   ```

2. Keep Node bound to loopback. Only enable `TRUST_PROXY=1` behind a trusted reverse proxy that overwrites `X-Real-IP` on every connection. This preserves per-address limits. This example assumes Caddy receives traffic directly at the public edge. Replace the example hostname with a domain pointing to the server. Allow inbound TCP 80 and 443 for HTTPS and certificate validation. Block external access to 8787. See [Caddy automatic HTTPS](https://caddyserver.com/docs/automatic-https) and [WebSocket proxying](https://caddyserver.com/docs/caddyfile/directives/reverse_proxy#streaming).

   ```caddyfile
   coop.example.org {
       reverse_proxy 127.0.0.1:8787 {
           header_up X-Real-IP {remote_host}
       }
   }
   ```

3. Save the unit as `/etc/systemd/system/lion-slayer-relay.service`, then run `systemctl daemon-reload` and `systemctl enable --now lion-slayer-relay`. Validate the Caddyfile with `caddy validate --config /etc/caddy/Caddyfile` and load it. Caddy can close WebSockets on reload, so avoid reloads during play. Check `curl -fsS https://coop.example.org/healthz` from outside the server. This only checks HTTP readiness.
4. Configure all players with `wss://coop.example.org/v1`. Test a room across independent internet connections with the same game version. Verify an action in each direction, interruption and reconnect on both sides, room lock, and a checkpoint recovery after the grace period. Monitor resource usage and bandwidth during a full campaign before scaling up.

### Settings

| Variable | Default | Purpose |
| --- | --- | --- |
| HOST | 127.0.0.1 | Listen address behind the proxy |
| PORT | 8787 | HTTP and WebSocket port |
| GRACE_SECONDS | 45 | Seat retention after disconnect detection, integer from 1 to 300 |
| TRUST_PROXY | unset | Set to 1 only as described above |

A room code gives access to the lobby. Share it privately with trusted players. Each seat has a separate random reconnect token. The relay logs its listening address only. Keep packet contents, room codes and tokens out of proxy logs, crash reports and diagnostics. WSS protects traffic between each game and the TLS terminator. The operator can see the traffic.

## Delivery and limits

- The native game uses WebSocket text JSON arrays at `/v1`. Browser Origin headers are rejected. The first frame is `host`, `join` or `resume`. A `welcome` establishes a seat. Seat 1 is the host. IDs are never reused. The host can lock joins and kick guests. A locked room still accepts valid resumes.
- Reliable `data` frames have independent per-seat sequence numbers in each direction. An acknowledgement confirms storage at the relay. It does not confirm remote gameplay success. A resume supplies the last processed inbound sequence. The reply includes the last accepted outbound sequence. Each side replays only later frames. Cursors are disposable. A departed guest's pending destination ID is retired. The relay resends outstanding departure markers to a returning host in sequence order. Clients ignore repeated markers.
- `away` and `back` represent transient loss. The relay sends the current absence list after a welcome. An explicit leave or grace timeout ends the seat. A host departure ends the room. The relay allows three seconds to drain final data before closing a socket after a terminal error.
- Per address, up to 120 upgrade attempts can burst, replenishing at two per second. Per WebSocket the budgets refill at 300 messages and 4 MiB per second, with bursts of 2,304 messages and 12 MiB. Base64 fields are limited to 512 KiB for data and 4 KiB for cursors. Replay queues hold up to 8 MiB or 2,048 data entries per destination plus up to 127 host departure markers and 64 MiB of data across the process. A queue overflow disconnects the affected guest to avoid silently skipping state.
- Caps are 128 rooms, 256 concurrent WebSockets and 128 lifetime seat IDs per room. Production capacity still needs measurement. A failed handshake, bad sequence, invalid frame or exhausted budget can close the connection. If resumption is unavailable, restore from the last shared checkpoint.
