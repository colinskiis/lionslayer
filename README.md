# Lion Slayer

A five-act roguelike deckbuilder for one player or two players on the same local network.

## Play on Mac

[Download Lion Slayer for Mac](https://github.com/colinskiis/lionslayer/releases/latest/download/Lion-Slayer-macOS.zip) · [All releases](https://github.com/colinskiis/lionslayer/releases)

Unzip the download, move **Lion Slayer** to Applications and open it. The build supports Apple silicon and Intel Macs. It is signed locally and has no Apple notarization. If macOS blocks the download, you can run the source with Godot using the steps below.

## Play from source

Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) (standard edition). The game includes the art and music. No Python, asset downloads or export templates are required to play.

```sh
git clone https://github.com/colinskiis/lionslayer.git
cd lionslayer
./Play.command
```

On Mac you can double-click **Play.command**. On Linux use the commands above. On Windows use **Play.bat** with Godot on your PATH as `godot`. Both launchers accept the `GODOT` environment variable for a custom executable path. The first import takes longer. For updates, run `git pull --ff-only` in the checkout and launch again.

You can also import `project.godot` in the Godot project manager and press **F5**.

## Difficulty

Choose **Difficulty** beside the roster before embarking. Explorer is the default for new sessions and older saves. Continuing restores the saved difficulty. In co-op the host chooses the level for both heroes. Unlocks work on every level.

| Level | Recurring energy | Boss HP increase by act | Boss attack increase by act | Other enemy HP and attack increase by act |
| --- | --- | --- | --- | --- |
| Explorer | Original rules | None | None | None |
| Hunter | Up to 4 | 0 / 0 / 15 / 22 / 25% | 0 / 0 / 15 / 20 / 22% | None |
| Slayer | Up to 4 | 5 / 10 / 30 / 42 / 48% | 5 / 10 / 30 / 36 / 40% | 0 / 5 / 10 / 15 / 20% |
| Legend | Up to 4 | 10 / 20 / 50 / 70 / 80% | 10 / 20 / 45 / 57 / 60% | 5 / 10 / 20 / 25 / 30% |

Scaling applies to both Emperor phases and to base damage per hit before combat effects. Cards can grant energy above four. When a hero reaches the cap, remaining boss relics and other unowned relics replace further energy relic offers.

For a seeded solo comparison, run `python3 tools/run_playtest.py results.jsonl --runs-per-hero 100 --difficulty Hunter` after importing the project. Use a new output filename for each difficulty. Each batch runs the same 100 seeds for each hero with three rotating build preferences.

## Two-player co-op on a local network

Use the same game build on both computers on a trusted home network. Allow local network access if macOS asks. Each person picks a profile and an unlocked hero, then clicks **Co-op**.

1. On one computer choose **Host game**.
2. On the second computer wait for the address to appear or type the host's local IP, then click **Join game**.
3. Check the guest hero and address on the host, then click **Start together**. Use **Resume together** with the same profiles and host to load the last shared map.

Both players play during the same turn. Enemies have 70% more HP, including the Emperor's second phase. After both players end their turn, enemies attack both heroes. Each player has independent cards, energy, gold, relics, potions and health. A fallen hero ends the run for both players. The host chooses the route once both partners have finished their private rewards and choices. Events use a smaller shared pool to avoid separate fights and lethal branches.

Co-op checkpoints are separate from solo saves, one per profile and role. Leaving during a room returns both players to the last shared map on resume. The first checkpoint is after both opening blessings. Starting a new co-op run replaces the checkpoint for that role.

The game uses Godot ENet on UDP 28764 and discovery on UDP 28765. Use direct IP if discovery fails. This mode is for a trusted LAN without a matchmaking server. Guest Wi-Fi with device isolation may prevent connections. For a two-process smoke test, import the project in Godot first and run `python3 tools/verify_coop.py`. It uses isolated profiles, plays an opening fight, reconnects, then accelerates subsequent battles to check the campaign through victory.

## Map tools

Use the pen in the bottom left to trace a route. The eraser removes ink inside the small circle around the cursor. The paper clears all your drawings on the map. Press Escape or click the active tool again to choose rooms. Ink stays on the current act’s map and is included in saves and co-op checkpoints. Each player has their own marks.

Each guardian offers one of two exclusive relics as a fourth blessing option. The map generator prevents consecutive elite rooms, consecutive shops and three consecutive campfires, including at branches that merge before a boss.

## Features
- **7 Playable Heroes** (3 starter + 4 unlockable):
  - **Bengal Ravager (Tiger)** — Strength, Bleed, heavy strikes
  - **Canopy Trickster (Chimpanzee)** — Bone Shivs, Poison, Thorns, and **Climb** (stacking dodge)
  - **Sky Talon (Eagle)** — **Soar** aerial momentum, Wind Feathers, sweeping Gales
  - **Tidebreaker (Shark)** — *Unlock by beating the Act I Boss with Tiger, Chimp, and Eagle* — **Submerge** & Bleed
  - **Frostfang (Wolf)** — *Unlock by beating the Act II Boss with Tiger, Chimp, Eagle, and Shark* — **Pack** spectral allies
  - **Moundwarden (Anteater)** — *Unlock by beating the Act II Boss with Tiger, Chimp, Eagle, Shark, and Wolf* — **Living Deck** gives 6 Max HP per playable card in the permanent deck. Forage restores HP, Blood Price spends HP, and Earthen Armor builds Block and Thorns.
  - **Bramble & Ember (Dog & Cat)** — *Unlock by defeating the Jade Queen in Act III with all six other heroes* — One deck and health bar, with follow-up effects for alternating Dog and Cat cards.
- **5-Act Campaign** covers Sunlit Savanna → Twilight Canyon → Moonlit Mangroves → The Ashen Stair → Pride Citadel, each opening with a unique Ancient Guardian blessing and full HP restoration.
- **368 Cards**, 39 Relics, 10 Potions, Compendium, 5 Customizable Save Profiles, and **Save & Quit / Continue Run**.
- The card expansion adds 30 illustrated cards per character. Each of the 21 builds gets four common, four uncommon and two rare cards, all upgradeable.

## Testing

After the first import, run `python3 tools/verify.py` to check gameplay, upgrades and map generation in a disposable project. Use `python3 tools/verify_coop.py` for the two-process LAN test. Both require Godot on PATH. The raw gameplay test scripts modify profiles, so use these isolated runners.

See [music and recording credits](MUSIC_PLAN.md) and [Godot engine credits](https://godotengine.org/license/).
