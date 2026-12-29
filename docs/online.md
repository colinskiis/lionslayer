# Online co-op for 2–4 players

Use the same game version on every device. Source and packaged games use the permanent Mac mini relay by default. Players need no Cloudflare account or router changes.

## Start a game

1. From the approved home network, choose your profile and difficulty, then **Co-op → Online → Host online**.
2. Choose **Copy room code** or **Copy invite** and share it privately. Anyone with the code and matching game version can take an open seat before the game starts.
3. Guests can join from any connection. Enter the 10-character code or paste the whole invite into **Room code or invite**, then choose **Join with code**.
4. Pick heroes and press **Ready**. The host chooses **Start together**. Keep the host game open and awake.

The hosting restriction applies only to creating a room. If hosting is denied, you can still join. If a guest sees that the room already started, only the original seats can reconnect. A full room has four players.

The game never starts a temporary tunnel automatically. If the server is unavailable, retry, switch to **Nearby Mac** or **Wi-Fi LAN** for local play, or explicitly choose another online option below.

## Temporary hosting

1. In the Mac app with bundled tools, choose **Co-op → Online → Use temporary hosting → Host online**. Allow up to a minute for the room to open.
2. Choose **Copy invite** and send the whole invitation privately to each guest. It includes a room code and a temporary server address.
3. Guests choose **Use temporary hosting**, paste the whole invite and click **Join with invite**. Guests without bundled tools can use **Use a custom relay** as described below. Only accept invites from people you trust.
4. Pick heroes and press **Ready**. The host chooses **Start together**. Only returning seats can reconnect after the party starts.

Keep the host game open and the Mac awake. Leaving the room closes the tunnel. Hosting again creates a new invitation. If Cloudflare temporarily limits new rooms, wait before retrying. Nearby Mac and Wi-Fi LAN work independently of Cloudflare.

## What hosting shares

Temporary hosting runs a single-room relay on a loopback port and starts a [Cloudflare Quick Tunnel](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/) with a temporary configuration. It does not use your account or update DNS. The relay gets a public address while the room is open. Guests need the code to join. The host-only path stays out of the invite. Anyone with a full invite can join an open seat before play begins.

For both permanent and temporary hosting, guest connections use WSS. Cloudflare terminates TLS, so it and the relay can see game traffic including profile names and room codes. Use a trusted group and avoid sensitive profile names.

## Custom relay and source builds

Choose **Use a custom relay** for an existing trusted WSS endpoint. This is also the initial mode when no default server is configured, even if hosting tools are installed. A host enters the address and chooses **Host online**. Guests can paste a full invite in **Room code or invite**, check the address and select **Join with code**. The 10-character code alone works when everyone has already entered the same address. An invite for a different server, including a legacy temporary invite, requires **Use a custom relay**. Review the destination before joining. Choose **Use default server** to switch back.

## Recovery and saves

- Keep the app open after a connection drop. The default relay retains a seat for 45 seconds after detecting a disconnect. The game reconnects automatically and replays unacknowledged messages in order. Pointer movements can be skipped.
- If a player quits the app, the relay restarts or the grace period expires, regroup in a new room with the same host, profiles and party size. Choose **Resume together**. A shared save may be one checkpoint behind a player's latest local save. If this option is absent, check the profiles and host before starting a new run.
- Maps save after everyone arrives. Use **Menu → Return to Title → Save & Return** for a planned break. Saving in a fight preserves the encounter at its start. Progress since the last successful shared save can be lost after a crash. A room code alone cannot recover a run.

## Permanent service

Follow the [relay deployment guide](../relay/README.md) for a single Node process behind TLS. Test the health check, a fresh room, reconnects and checkpoint recovery from another network. Keep all connections on the same process. A second process would have a different set of rooms. Schedule restarts between sessions.

The public guest endpoint `wss://lionslayer.drcolinmacleod.com/v1` comes from `online/relay_url` in project.godot. Mac exports include this setting. Treat packaged addresses as public. Keep credentials and private host paths out of that setting. A nonempty `LS_RELAY_URL` environment variable overrides the project default. A URL such as `ws://127.0.0.1:8787/v1` is for local testing only.

Successful custom connections remember non-temporary addresses in `user://relay.cfg` unless `LS_RELAY_URL` is set. The remembered address only fills the custom field. Stale Quick Tunnel addresses in saved settings or project defaults are ignored. Invites never replace the configured server. Room credentials stay in memory.

## Repeatable checks

From the project root, with Godot 4.7.2 on PATH, Python 3, Node 22+ and OpenSSL installed, run

```sh
npm ci --prefix relay --ignore-scripts
python3 tools/verify_online.py --campaigns --local
```

This starts disposable local servers, checks fresh and returning profiles, rejected hosts, room locks, code and invitation joins, WebSockets, plays scripted games at each party size, plays campaigns, simulates delay, jitter and a cut TCP connection, kills the relay during an interrupted save and checks LAN. Add `--nearby "/Applications/Lion Slayer.app/Contents/MacOS/LionNearby"` for a two-player Mac helper check. Add `--shots playtest/online/frames` to render four clients and capture the recovery sequence. Omit `--campaigns --local` for a shorter run. Game tests redirect profiles and saves to temporary directories.

To test the packaged hosting tools with the public edge simulated locally, run the first command below. It checks the menu, cleanup and separate two-, three- and four-player games. The second command opens a **real temporary public tunnel** and runs four clients on this Mac. Change the player count for smaller groups. Allow time between launches to avoid service limits.

```sh
app="/Applications/Lion Slayer.app"
python3 tools/verify_quick.py "$app"
python3 tools/verify_coop.py --quick-host "$app" --campaign --players 4 --rooms 7
```

For a separate-network test, use the same source revision on two networks with a reachable test relay. Start one host and one guest per other seat. Use unique slots from 0 to the player count minus one.

```sh
python3 tools/verify_coop.py --online "$RELAY" --players 2 --campaign --slot 0
python3 tools/verify_coop.py --online "$RELAY" --players 2 --campaign --slot 1
```

The host shows the private code on the controlling terminal, separate from redirected logs. Share it privately. The guest enters it at a hidden prompt. Keep invites and codes out of logs. Guests have three minutes to join. Add the same `--rooms 6` to both commands for a short run. Save the logs privately and run `python3 tools/compare_online.py host.log guest1.log` with one log per guest after the host log. This compares the ordered checkpoint, battle and outcome records and each guest's inventory digest by floor and hero. The clients do not share files. The local multi-process campaign driver performs these comparisons automatically.
