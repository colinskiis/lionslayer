# Lion Slayer

A five-act roguelike deckbuilder for solo play or 2–4 players online or on a local network.

Choose a profile the first time you play. After that, the game opens on the hero screen with your last profile. Click your name in the upper left to switch players or edit a profile.

## Tiger animation prototype

Double-click **Try Tiger.command** on Mac for a standalone practice fight. It uses a separate save directory and requires Godot. The default practice fight gives you a fixed hand and eight Energy each turn. Play **Crimson Frenzy** in slow motion to see each impact. Try **Savage Pounce** to leap and draw **Rending Claw**. Combine **Iron Guard** and **Primal Roar**, then end the turn to parry the lioness. Use **Fight boss** for a longer encounter or **Restart** to reset the hand.

Choose **Tiger · Prowl** in the practice menu to try a normal three-Energy turn. Play **Prowl**, **Iron Guard**, then **Twin Fangs**. **Heavy Paws** now costs zero and hits twice for 13 damage. The other Attack goes back to full cost.

For a regular run, launch **Play.command** and choose Bengal Ravager. The new poses also appear in hero selection. Solo combat uses the new timing. Co-op keeps its existing network timing. The practice controls and extra energy are exclusive to the practice launcher.

Run `"./Try Tiger.command" --verify` to exercise the motion and impact checks in a rendered Godot window at a fixed 60 fps.

## Play on Mac

[Download Lion Slayer for Mac](https://github.com/colinskiis/lionslayer/releases/latest/download/Lion-Slayer-macOS.zip) · [All releases](https://github.com/colinskiis/lionslayer/releases)

Unzip the download, move **Lion Slayer** to Applications and open it. The build supports Apple silicon and Intel Macs. It is signed locally and has no Apple notarization. If macOS blocks the download, you can run the source with Godot using the steps below.

## Play on Windows x64

[Download Lion Slayer for Windows x64](https://github.com/colinskiis/lionslayer/releases/latest/download/Lion-Slayer-Windows-x64.zip)

Choose **Extract All** and keep the entire Lion Slayer folder in a writable location such as Documents. Double-click **Lion Slayer.exe** in the extracted folder. No installer, Godot or Go installation is required. The game has no Windows publisher certificate.

From the profile or hero screen, open **Menu → Settings → Check for Updates**. Review the notes, then select **Install & Restart**. Close other copies first. Checks run only on request. The helper verifies the signed Windows ZIP before installing it. Profiles and saves stay in `%APPDATA%\Godot\app_userdata\Lion Slayer`. If you have a preview without the updater, extract this release into a new folder once.

For [online co-op](docs/online.md), match the game version on all computers. The host opens **Co-op → Online → Host online** on the approved home network. Guests choose **Co-op → Online**, paste the invite or enter the room code, then choose **Join with code**. **Nearby Mac** and the built-in temporary hosting helper are Mac-only.

### Build the Windows ZIP

Install Godot 4.7.2 Standard, matching Windows x86-64 export templates, Python 3 and Go 1.23 or newer. Run `python tools/windows/package.py` from the repository root. Set `GODOT` to your engine executable if it isn't on PATH. The script creates `build/v<version>/Lion-Slayer-Windows-x64.zip` without publishing it. Run `go test ./...` in `tools/windows/updater` to check validation and rollback.

On the release Mac run `xcrun swift tools/macos/SignUpdate.swift build/v<version>/Lion-Slayer-Windows-x64.zip` with the existing release key. Upload the Windows ZIP and its adjacent `.sig` together with both Mac assets to the same draft before publishing. Keep these asset names stable. The Windows signature is for in-app verification and is separate from Windows publisher signing.

## Update on Mac

Install version 1.6.6 or later once as `/Applications/Lion Slayer.app`. From the profile or character screen, open **Menu → Settings → Check for Updates**. Review the release notes and select **Install & Restart**. Updates are disabled during runs. The updater replaces the app bundle only and leaves profiles, saved runs and preferences in place. All players should use the same version for co-op.

Checks contact GitHub only when requested. Only newer stable releases with signed Mac archives are eligible. If the app is outside Applications, the download cannot be verified, or your account lacks permission to install there, the current app stays in place.

### Preparing a Mac update

1. On the release Mac, set a new three-part `config/version` in `project.godot`. Use Godot 4.7.2, Xcode and npm. Packaging downloads checksum-verified Node and cloudflared builds for both Mac architectures. Run `tools/macos/package_release.sh` from the checkout. It uses the installed Mac runtime by default, or accepts a standard Lion Slayer app bundle path as an argument. It does not install or publish anything.
2. Test the ZIP from `build/v<version>/`. Publish a stable GitHub release for the matching `v<version>` tag in `colinskiis/lionslayer`. Add plain-text release notes. Attach **both** `Lion-Slayer-macOS.zip` and `Lion-Slayer-macOS.zip.sig` with those exact names. Each version needs a new tag. Pushing to main alone does not distribute an update.
3. Check from a Mac on an earlier updater-enabled version. The first move from a pre-1.6.6 version requires a manual install.

The helper verifies the archive with the Ed25519 public key in `tools/macos/update.pub` before extracting it. Keep an encrypted backup of the private key at `~/Library/Application Support/Lion Slayer Release/update.key` outside the repository. Never distribute that key or replace the public key in an existing update channel. Update signing is separate from Apple notarization.

Run the version and integrity tests with `xcrun swiftc -DTESTING tools/macos/Updater.swift tools/macos/TestUpdate.swift -o /tmp/test-lion-update && /tmp/test-lion-update`.

## Play from source

Install [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/) (standard edition). The game includes the art and music. No Python, asset downloads or export templates are required to play.

```sh
git clone https://github.com/colinskiis/lionslayer.git
cd lionslayer
./Play.command
```

On Mac you can double-click **Play.command**. On Linux use the commands above. On Windows use **Play.bat** with Godot on your PATH as `godot`. Both launchers accept the `GODOT` environment variable for a custom executable path. The first import takes longer. For updates, run `git pull --ff-only` in the checkout and launch again.

You can also import `project.godot` in the Godot project manager and press **F5**.

## Savanna Vending Co.

Each act has a different robot shopkeeper and a pet cat. Click the cat to hear about it. Click the keeper or **Browse** to view the shelves. Select an item, then pull the lever or press **Buy**. Hover over purchases in the collection tray for details. You can remove one card per visit. Use **Back** or **Esc** to return to the fireplace. Browsing again or loading a save preserves the offers, sale and purchases.

Click the little machine on the side table or press **Claw** to spend 200 gold for a guaranteed random common, uncommon or rare relic you don’t own. Winning a relic that was for sale marks it sold. Claw prizes also appear in the collection tray.

On a Mac with Godot installed, double-click **Try Market.command** for a separate preview with practice gold. Use **1–5** to switch acts, **H** to change heroes, **P** to cycle party sizes and **C** to switch between the campfire and shop. The preview uses stand-ins for other players. Run `"./Try Market.command" --verify` to check the rendered scenes and interactions.

## Combat indicators

The knife signals less than 8 damage, the sword 8–15, and the scythe 16 or more. The weapon counts all hits before Block. For example, 6 × 3 shows a scythe. If Slash and your hero take different amounts per hit, the number shows the total. Hover over the badge for targets and effect amounts. Icons above enemies show planned effects, while those below the health bar show current effects. A broken purple blade means Weak.

Each hero’s energy frame dims when you have no energy left.

## Game menu

Music starts off by default. The music button remembers your last volume. Existing settings are preserved.

Open **Menu** in the upper right to change settings, view Run History, browse the Compendium or read Comics. While choosing a profile you can open Settings or quit. In **Compendium → Cards**, turn on **Show undiscovered cards** to see every card and hover to compare upgrades. This leaves discovery progress unchanged.

**Quit Game** closes the app. During a run, confirm **Save & Quit** to save first. To stay in the game and switch heroes or profiles, choose **Return to Title → Save & Return**. If you leave during combat, the encounter restarts when you resume.

## Hero comics

Open **Menu → Comics** and pick an unlocked hero. Each of the ten comics tells a hero’s story in ten pages, with two illustrated panels per page. Comics unlock with their heroes on each profile. Bramble and Ember share a story. Turn pages with **Previous** and **Next** or the arrow keys. **Esc**, **Close** and **Finish** return you to the comic list without changing your hero.

## Difficulty

Choose **Difficulty** beside the roster before embarking. Explorer is the default for new sessions and older saves. Former Hunter runs continue on Explorer. Slayer and Legend saves retain their original difficulty. In co-op the host chooses the level for everyone. Rivercoil requires a Slayer victory. Bristle requires a Legend victory. Other hero unlocks work on every level.

| Level | Recurring energy | Boss HP increase by act | Boss attack increase by act | Other enemy HP and attack increase by act |
| --- | --- | --- | --- | --- |
| Explorer | No cap | 0 / 5 / 25 / 32 / 24% | 0 / 5 / 22 / 26 / 20% | 0 / 2 / 17 / 23 / 14% |
| Slayer | Up to 4 | 5 / 10 / 30 / 42 / 48% | 5 / 10 / 30 / 36 / 40% | 0 / 5 / 17 / 23 / 28% |
| Legend | Up to 4 | 10 / 20 / 50 / 70 / 80% | 10 / 20 / 45 / 57 / 60% | 5 / 10 / 24 / 30 / 36% |

Scaling applies to both Emperor phases and to base damage per hit before combat effects. Cards can grant energy above four. When a hero reaches the cap, opening gifts stop offering permanent Energy increases.

For recursive combat search, campaign forks, card and relic comparisons, and the offline dashboard, see the [balance lab guide](docs/balance-lab.md). Run `python3 tools/verify_balance.py` to check replay fidelity. The current balance tests exclude potion decisions.

For a seeded solo comparison, run `python3 tools/run_playtest.py results.jsonl --runs-per-hero 100 --difficulty Slayer` after importing the project. Use a new output filename for each difficulty. Each batch runs the same 100 seeds for each hero with rotating build preferences.

For a larger comparison, run these commands from the project root using new output directories. Apply the balance changes between the first and second commands. The default first batch covers 1,000 seeds per hero. The second replays the last 200 seeds per hero. The report checks for missing or duplicate runs, groups outcomes by draft preference, and pairs the two sets by hero and starting seed.

```sh
python3 tools/slayer_study.py build/before
python3 tools/slayer_study.py build/after --count 200 --start 800
python3 tools/summarize_slayer.py build/before --after build/after
```

Each study keeps a snapshot of the gameplay scripts, logs and campaign results. The bot uses the live combat rules in isolated Godot processes with presentation work disabled. It scores affordable follow-ups in the visible hand and rotates drafting preferences. Actual decks mix strategies. The card report compares decks at the first Act III fight to avoid counting late pickups as early advantages. These comparisons are observational.

## Co-op for 2–4 players

1. Run the same version on every computer. Pick a profile and click **Co-op**. The lobby shows the game version.
2. Choose a connection method on all computers.
   - **Online** — Choose **Host online** from the approved home network and share **Copy room code** privately. Guests can join from anywhere with the same game version. Enter the code or paste the full invite, then choose **Join with code**. Keep the host game open. See [online play](docs/online.md) for recovery and other hosting options.
   - **Nearby Mac** (Mac builds with the helper, macOS 12 or newer) — Keep Wi-Fi on and the Macs nearby. Choose **Host nearby** and share the 12-character room code only with your group. Guests enter it and choose **Join with code**. Allow Local Network access if prompted. A new room gets a new code. Apple peer-to-peer Wi-Fi and local network paths are tried automatically.
   - **Wi-Fi LAN** (all platforms) — Choose **Host game** on one computer. Guests click **Join game** after the host address appears, or enter the host’s IPv4 address and press Return.
3. In the shared lobby, pick an unlocked hero and press **Ready**. Choose **Change hero** to unlock your selection. When everyone is ready, the host chooses **Start together**. To resume a saved game, use the same profiles, host and party size. **Resume together** restores the original heroes.

Online rooms reconnect automatically after short interruptions. Keep the game open. If the room closes, have the same host open another room and invite the same party. Choose **Resume together** to use the newest checkpoint everyone still has. An interrupted fight can roll back to the last shared map. Each player keeps saves on their own device.

If LAN Join times out, check the address on the host, keep both games open, and use the same non-guest Wi-Fi. On each Mac, check **System Settings → Privacy & Security → Local Network** for Lion Slayer or Godot. Allow incoming connections for the game if prompted. A host that responds without opening the lobby may be on a different game version. Use a trusted LAN that allows devices to communicate. Direct joining uses UDP 28764 and discovery uses UDP 28765.

Everyone votes on the next map stop. You can change your vote until the last player votes. Agreement moves the party immediately. A split triggers “Eeny, Meeny, Miny, Mo” and gives each distinct nominated stop an equal chance. Portraits mark votes, and everyone sees map cursors, clicks and drawings. Erasing or clearing affects the shared map.

The host sets difficulty. The party display shows who has ended their turn. Everyone plays during the same turn with individual hands, potions, health, energy and rewards. After pressing **End Turn**, you can press **Cancel** to keep playing while a teammate is still taking their turn. When the last surviving hero ends their turn, the enemies act. **E** and **Space** also toggle readiness. In solo, **End Turn** commits immediately, letting any attack in progress finish. Each additional hero adds 70% of base enemy HP, including both Emperor phases. Enemies attack each surviving hero. A fallen hero sits out the rest of the fight. If the party wins, everyone can collect rewards and fallen heroes return with 1 HP on the map, even after a boss. The party loses when all heroes fall.

Shared chests offer one relic per player. When the party runs low on unowned relics, an already-owned choice grants 5 Max HP instead. Point with your hero’s hand, paw or tail and click to lock in your choice. Matching picks start an automatic thumb war. Three or four contenders start with a tug-of-war. Each contender has equal odds. Uncontested picks are safe and the other contenders draw from the unclaimed relics. You can also skip. Saving before everyone picks lets you choose again on resume. Saving during the animation keeps the result.

Co-op checkpoints are separate from solo saves. Each profile holds one host and one guest checkpoint. Choose **Menu → Return to Title → Save & Return** on any machine to save everyone’s room and return the party to the title screen. **Menu → Quit Game → Save & Quit** also closes the app on the device that requested it. Combat resumes at the start of the same encounter. Reconnect with the same profiles and host, then have the host select **Resume together**. Shared maps also save automatically after everyone arrives. Solo combat events are excluded from shared mystery rooms.

To test with disposable profiles after importing the project, run `python3 tools/verify_coop.py --players 4` with 2, 3 or 4 players. The test plays an opening fight, reconnects and accelerates subsequent encounters to check progression, victory and team defeat.

To build Nearby with Xcode installed, run `tools/macos/build_nearby.sh /tmp/LionNearby`. Add `--nearby /tmp/LionNearby` to the co-op test command. To include the helper in a Mac export, run `tools/macos/install_nearby.sh "/path/to/Lion Slayer.app"` before signing the app. The helper forwards local ENet packets over an encrypted connection authenticated by the room code. It closes when the session ends.

## Mystery rooms and Slash

One randomly placed chest appears in every five question marks you visit, in both solo and co-op. Each other question mark has an 18.75% chance to start a normal fight with normal rewards. Overall, expect 20% chests, 15% fights and 65% events. **Hushbell** is a common relic that turns surprise fights into events for the whole party. It preserves chests and optional event challenges.

Marked treasure rooms are separate. The 28 ordinary solo mysteries and 20 shared mysteries each cycle through their full pool before repeating. Slash’s den and each lesson appear at most once per run. Saving and continuing preserves your place in the rotation.

The Lion Cub’s Den can appear once per solo run, even if you choose the stash. Win the Stray challenge for 30 HP Slash or take Injury and defeat the 60 HP Fierce Cub for 45 HP Slash. Block absorbs ordinary combat damage first, then Slash takes what remains up to his current HP. Excess damage reaches your hero. While alive he recovers 1 HP at the start of each player turn. At zero he stays beside the hero until you choose **Revive Slash** at a campfire, restoring half his maximum HP rounded up.

While Slash is awake, each shop offers one of six companion cards and one of three companion relics while supplies last. The claw can also award those relics. Treasure chests have a one-in-three chance to offer an unowned Slash relic. If Slash falls, his cards still work at their base values. Reviving him restores the bonuses.

While Slash has lessons left and is awake, each solo story event has a one-in-four chance of a training encounter. Learn each lesson once per run. **Paws Above the Falls** grants 4 opening Block while Slash is awake. **A Sip of Moonlight** adds 1 HP to his recovery each turn. **A Roar of His Own** grants Slash 12 Max HP.

## Act gifts and treasure

Each act opens at full HP. Kazi always welcomes you to Act I. His **Ivory Carving** upgrades one card and grants 4 Max HP immediately. Each later act randomly selects one of its three visitors for the whole party. Each hero chooses from three personal offers drawn from that visitor’s eight exclusive blessings. The three choices include at least two kinds of reward. Every blessing leaves a relic in your bar. Hover over it to see the giver, act and any cards changed. When you finish choosing, the map opens automatically. In co-op, the party can move once everyone has chosen.

| Act | Blessing givers |
| --- | --- |
| I · Sunlit Savanna | Kazi |
| II · Twilight Canyon | Safi, Baro, Nuru |
| III · Moonlit Mangroves | Moyo, Luma, Tamu |
| IV · The Ashen Stair | Kito, Asha, Roko |
| V · Pride Citadel | Eli, Zuri, Nala |

- **Relics** can grant a persistent effect or a pair of related gifts. Recurring Energy bargains respect the Slayer and Legend cap.
- **Legendary cards** come from relics. Preview the card before you take the relic. It grants the card once. Only the main card joins your deck. Generated cards disappear after the fight and never grant Anteater permanent HP. See the Blessings filter in the Compendium.
- **Deck changes** let you choose individual cards. For a sacrifice, select the card to destroy first and the one to improve second. The change takes effect when you confirm or choose a replacement.
- **Trials** track progress on the relic bar. **Boons and bargains** range from a single revival to a weakness for the Emperor. Different weaknesses stack for the party. Safi’s Hidden Path marks alternate next-row rooms in green. The party can take one such shortcut per act. The map shows whether the next mystery visit will uncover a chest.
- The Sun-Mane Warden remains the first boss. Defeating a boss in Acts I–IV offers one ordinary relic alongside the card and gold rewards.

On the battle rewards screen, hover over a relic to see its effect. Click once to take it, or leave it unclaimed when you continue. Card rewards open a separate screen where you can choose a card or skip.

Click a treasure chest to open it, collect its gold and choose one of three distinct unowned relics. If fewer remain, the chest offers what is left. Continuing preserves the chest, its choices and claimed loot.

In combat, red bars show unprotected HP. A blue bar and a numbered shield show active Block. The number inside the bar always shows HP.

## Map tools

Use the pen in the bottom left to trace a route. The eraser removes ink inside the small circle around the cursor. The paper clears all your drawings on the map. Press Escape or click the active tool again to choose rooms. Ink stays on the current act’s map and is included in saves and co-op checkpoints. Each player has their own marks.

The map generator prevents consecutive elite rooms, consecutive shops and three consecutive campfires, including at branches that merge before a boss.

## Features
- **25 Bestiary entries** including the Tusk Runner, Canyon Vulture, Marsh Crocodile, Cinder Porcupine, Crown Buffalo and Citadel Rhino. Normal and elite formations rotate separately in each act. You see every formation in a pool before one repeats, even after saving and continuing.
- **10 Playable Heroes** (3 starter + 7 unlockable). Every hero starts with four 1-Energy attacks for 6 damage and four 1-Energy defenses for 5 Block. Moundwarden gets three distinct class cards. All other heroes get two. The basic attacks upgrade to 9 damage and the defenses to 8 Block.
  - **Bristle (Honey Badger)** — Defeat the Act V boss with any hero on Legend. Start with Twist Free and Musk Spray.
  - **Rivercoil (Python)** — Start with Drop Strike and Venom Drop. Suppress attacks with Constrict, evolve cards with Shed or spread Poison with Venom.
  - **Bengal Ravager (Tiger)** — Combo, Prowl, Vulnerable. **Rending Claw** costs 2 Energy and deals 14 damage, then applies 2 Vulnerable. Its upgrade deals 18 damage and applies 3 Vulnerable. Tiger also starts with **Boulder Lift**, which grants 7 Block and makes your next Attack cost 1 less, even on a later turn. **Prowl** is a Power. Each Skill reduces the cost of your next Attack this turn by 1, down to zero. **Prowl+** costs 0 and starts in your opening hand. Any Attack spends the discount, including free and X-cost Attacks. X still spends your available Energy. **Twin Fangs** repeats the next Attack this turn for free. **Dread Call** halves Attack damage you take from Vulnerable enemies. **Open Season** draws one card per Attack card against an already Vulnerable enemy, including attacks that hit multiple times or strike several enemies.
  - **Canopy Trickster (Chimpanzee)** — The starting deck includes Thorny Vines and Sling Dart. Choose **Climb** for dodge, **Discard** for card draw and Energy, or **Shivs** for cheap attacks.
  - **Sky Talon (Eagle)** — Start with Sky Dive and Updraft. Choose **Soar** for harder hits, **Cycling** for empty-hand bonuses, or **Foresight** to see and play the top card.
  - **Tidebreaker (Shark)** — *Unlock by beating the Act I Boss with Tiger, Chimp, and Eagle* — **Submerge**, **Bites** or **Armor & Thorns**.
  - **Frostfang (Wolf)** — *Unlock by beating the Act II Boss with Tiger, Chimp, Eagle, and Shark* — Choose **Pack Swarm**, **Rapid Attacks**, or **Stalk**. Stalk uses Weak and Retain to buy time for attacks that land two turns later. **Pack** wolves each strike a random enemy for 3 damage at turn end. Triggering Pack early keeps your wolves. Lunar Fang starts combat with 1 Pack and grants 2 Block on every second Attack each turn. Pack Overrun adds 4 wolves. Pack Rush deals 7 damage plus 3 per wolf. Alpha Pounce deals 19 damage plus 5 per wolf. Trail Signs refunds 1 Energy with 4 or more Pack. Moon Scent refunds 1 Energy if you attacked this turn.
  - **Moundwarden (Anteater)** — *Unlock by beating the Act II Boss with Tiger, Chimp, Eagle, Shark, and Wolf* — Start at 50/50 HP. Shield Ants, Tunnel Ants and Moss Ants have Retain, so you can hold one until its match arrives. Merging removes Retain and copying. **Colony Instinct** costs 1 Energy (0 upgraded) and adds a copy of the first Merge card you play each turn to your hand. Each active instance adds one copy, up to the hand limit. **Living Deck** shuffles one temporary copy of a random Ant card from your deck into the draw pile at the start of each combat. Each Ant type you own has equal odds. The temporary copy can merge and does not grant HP. Living Deck adds 3 Max HP for each permanent addition, including copies and curses. Removing or changing a card leaves your HP intact. **Colony** starts each fight with 3 Ants. Ants carry over between turns without a cap. Your supply appears above Energy. The red hexagon on a card shows how many Ants it costs in addition to Energy. An X in the red hexagon spends all your Ants (minimum 1). **Overrun** deals 3 damage per Ant to one enemy and **Living Fortress** grants 3 Block per Ant. Both cost 1 Energy and upgrade to 4 per Ant. Like X-Energy cards, they are excluded from free automatic plays and Exhaust replays. Replaying a fixed-cost card from Exhaust still costs Ants. Repeating an effect pays only once. **Forage** heals you and **Blood Price** lets you trade HP for stronger cards.
  - **Dustbreaker (Armadillo)** — Unlock by defeating the Jade Queen in Act III with Tiger, Chimpanzee, Eagle, Wolf, Anteater, Shark and the Dog & Cat duo. **Sunscale** grants 8 opening Block. **Rolling Thunder** adds 1 damage per hit per Momentum. Lose 1 Momentum at turn end. **Bulwark** grants Block equal to Plating at turn end, then loses 1 Plating. **Fortified** lets you keep up to its value in Block between turns. **Delve** bursts every 3 Crystals, dealing 20 damage to all enemies the first time and 2 more with each subsequent burst that combat. Earth Heart adds Block to those bursts.
  - **Bramble & Ember (Dog & Cat)** — *Unlock by defeating the Jade Queen in Act III with the original six heroes* — Share one deck and health bar. Switch partners with Tag Team, mark enemies with Scent Hunt, or bring back discarded Attacks with Fetch.
- **5-Act Campaign** covers Sunlit Savanna → Twilight Canyon → Moonlit Mangroves → The Ashen Stair → Pride Citadel, each opening with a choice of blessings and full HP restoration.
- **588 Cards** including generated cards and evolutions, 162 relics including trial and boon badges, 10 Potions, Compendium, 5 Customizable Save Profiles, and **Save & Quit / Continue Run**.
- Each of the ten heroes has three builds. Dustbreaker has 16 expansion cards per build. Bramble & Ember have 18 Tag Team, 16 Scent Hunt and 16 Fetch expansion cards.

### Combining and replaying cards

The Anteater starts with one copy each of **Shield Ants**, **Tunnel Ants** and **Moss Ants**. All three are Merge cards available as common rewards. Playing any of the three sends the original and one extra copy to the discard pile. Each type can make up to six extra copies per combat. Matching cards glow yellow. Drag one onto another in your hand. A glow and a soft chime indicate a match. Drop to merge those two copies immediately for the rest of combat. You can also use **Merge pair**. Both copies must be upgraded to make an upgraded card. Merged cards cost 0, stop making copies and go to discard after play.

* **Shield Ants → United Shield** grants 19 Block (23 upgraded) and draws 2 cards every time you play it. Shield Ants grants 7 Block (9 upgraded).
* **Tunnel Ants → Tunnel Collapse** deals 20 damage to all enemies (24 upgraded). Tunnel Ants deals 6 damage (8 upgraded).
* **Moss Ants → Moss Queen** recruits 9 Ants and grants 1 Energy (2 upgraded).
* **Deep Roots** draws 1 card (2 upgraded) the first time you Exhaust a card each turn. **Twin Talons** is common. **Rich Soil** deals 3 extra damage per card in Exhaust. **Full Larder** costs 1 Energy (0 upgraded).
* **Bloodlust** grants 2 Strength (3 upgraded) the first time you pay HP for a card each turn. **Blood Pact** heals 4 HP (5 upgraded) at turn end if you paid HP for a card that turn. Each player tracks payments separately. Damage from enemies and relics does not count.
* **Feast Below** lets the Anteater Exhaust two matching cards to receive one upgraded, free copy for this combat. **Dig In** lets you replay an exhausted Attack. **Full Larder** automatically replays the most recently exhausted eligible Attack at turn start. Each Attack can be replayed once.
* **White Volley** gives the Eagle a Spectral Volley. Each spectral shot costs 1 Energy and creates another. Unused spectral shots Exhaust at turn end.

### Turn relics

* **Watchful Eye** shows the top card face-up on your draw pile.
* **Sun Vessel** carries unused Energy into your next turn. **Resting Stone** grants 3 Block per unspent Energy at turn end.
* **Second Sunrise** gives the party one extra turn after turn 1, before the enemies act. Keep your Block and start with 1 base Energy. In co-op, the party can own one **Second Sunrise** and one **Hushbell**. Both benefit everyone.

If ten full rounds pass without a hero, Slash or an enemy ending a round at a new combat low for HP, the fight is stalled. Each living enemy gains 1 Ritual after that round and each further stalled round. Reaching a new low resets the ten-round count. Bonus turns do not count as full rounds.

### Bristle the Honey Badger

Beat the Lion Emperor with any hero on Legend to unlock Bristle and his comic *Five More Minutes*. Previous Act V Legend wins in that profile’s saved history count. Bristle starts with 76 HP and **Amber Comb**, which grants 3 Biteback each turn.

- **Biteback** builds up until you fully block a hit. You spend the whole stack to strike back at that attacker. A partial block keeps your stack. Twist Free gives 7 Block and 5 Biteback, enough to counter a 7-damage hit for 8 on your first turn.
- **Musk** inflicts Weak. Use Musk Spray before Blind Swipe to deal extra damage and reduce the enemy’s next attack.
- **Thick Hide** uses Artifact to shrug off debuffs. Sting Reversal and Bolt Through spend 1 Artifact for bonus damage when available. Both work without Artifact. Bristle’s exclusive **Broken Fang** relic grants 5 Block and 1 Artifact at the start of combat.

### Rivercoil the Python

Beat all five acts with any hero on Slayer difficulty to unlock Rivercoil and his comic. Previous Slayer victories in the profile's saved history count. Rivercoil starts with 74 HP. River Knot draws two cards and grants 1 Energy on the first reshuffle of each combat.

Python has ten reward cards in each build. Mix them freely.

- **Constrict** reduces the enemy’s next Attack. Constrict 6 on a 5 × 3 attack prevents 6 total damage, leaving hits of 0, 4 and 5. It waits through non-attacking moves. Golden Spiral counts copies that apply Constrict in your permanent deck.
- **Shed** evolves a card when you play it. Young Fang grows from 10 to 15 to 22 damage. Quick Molt and Rebirth advance Shed cards in hand and in the draw and discard piles. **Rebirth** then draws 3 cards and Exhausts. It costs 1 Energy, or 0 upgraded. River Shrine grants Block each time a card evolves, as does Opal Husk. Forms reset after combat.
- **Venom** builds Poison. Venom Drop applies 2 Poison (4 upgraded) and 1 Weak. Toxic Whirlpool deals 8 damage and applies 2 Poison to each enemy. Emerald Moon stops enemy Poison from decreasing. Contagion spreads the printed Poison of single-target cards once to every enemy. Damage, Weak and Distill still affect only the selected target. Antivenom grants Block equal to that enemy’s Poison and Exhausts.

In co-op, Constrict protects each player and expires after the entire enemy attack. Emerald Moon preserves the party’s shared Poison. Contagion, Shed, Block and reshuffle bonuses belong to the player who triggered them.

Each hero can find an exclusive uncommon relic in shops, claw prizes and rewards. The Tiger gets Raking Claw, Chimpanzee gets Canopy Knot, Eagle gets Sky Ring, Shark gets Reef Fin, Wolf gets Moon Paw, Anteater gets Amber Queen, Dog & Cat get Tandem Bell, Armadillo gets Geode Shell, Python gets Opal Husk and Honey Badger gets Broken Fang. Trail Flask and Jade Hourglass are available to everyone, along with six new finds. Wild Honeycomb and Porcupine Quills aid survival. Sparrow Whistle and Copper Buckle draw cards. Spotted Fang poisons enemies and Rainbow Scarab rewards five-card turns.

### Splintered Tusk, Climb and Soar

* **Splintered Tusk** gives 1 extra Energy every turn and counts toward the recurring Energy cap. Its owner loses 9 HP at the start of each combat, before the first turn. This bypasses Block and Slash and can be lethal.
* **Climb** grants 25%, 50% or 75% dodge per hit for playing one, two or three Climb cards this turn. If Climb carries over, dodge starts at 25% and the first play refreshes it. Canopy Knot adds 5 Block on the first Climb play each turn.
* **Soar** adds 2 damage per hit per stack. Each Attack spends 1 Soar after all hits unless the card says otherwise. Dive Bomb, Cloudbreak and Solar Wheel spend all Soar for an extra 4 damage per stack on top of the regular bonus. Gain up to 5 Block from remaining stacks at turn end. Soar carries over without decay. Storm Plume grants 4 Block for the first area Attack each turn.

### Bramble & Ember

Dog cards are blue and Cat cards are amber. The last partner appears above the battle log. Hover over a card to preview switch bonuses or the Attack Fetch will return.

* **Tag Team** rewards alternating Dog and Cat cards. Trail Bond grants 5 Block and draws 1 card on your first switch each turn. Shared cards preserve the last partner, even across turns.
* **Scent Hunt** marks enemies with up to five stacks. Each stack adds 2 damage per Attack hit for everyone in the party. Pursuit attacks get 4 damage per stack on each hit. Run Them Down hits every enemy twice. All marks clear when the party finishes the turn.
* **Fetch** returns the most recently discarded Attack to your hand with its upgrades. The first successful retrieval each turn grants 1 Energy. Play Second Spring after the retrieval for 6 extra damage. Moonlit Relay gets stronger each time you play it this combat. Shared cards keep your current partner.

## Testing

After the first import, run `python3 tools/verify.py` to check gameplay, upgrades and map generation in a disposable project. Use `python3 tools/verify_coop.py` for the two-process LAN test. Both require Godot on PATH. The raw gameplay test scripts modify profiles, so use these isolated runners.

See [music and recording credits](MUSIC_PLAN.md) and [Godot engine credits](https://godotengine.org/license/).

## The Ivory Colossus and the Lion Emperor

The Ivory Colossus, an armored elephant, guards the Ember Gate in Act IV. The Lion Emperor rules Act V and takes on his Bloodmoon Ascendant form for the second phase. Existing encounter identifiers are retained for saved fights.

## Tiger and Shark

Tiger’s targeted Combo cards check whether you attacked that enemy this turn. When Combo triggers on an Attack, each qualifying hit deals 4 extra damage after multipliers. The card text includes this bonus. Barbed Grip, Track the Wound and Red Harvest need no target and gain their Combo bonus if you attacked this turn. A teammate's Attack and extra hits from the same card don't count. **Unstoppable** is a free Power that grants 4 Block once per card that triggers Combo, including Skills. Its upgrade starts in your opening hand. Savage Fang heals 6 HP after each victory.

Shark's Serrated Tooth deals 5 extra damage on your first Attack against each enemy. Submerge reduces incoming attack damage by 25% and lasts one turn per stack. Some cards, including Breach, have their own bonus while submerged. **Surface Break** costs 1 Energy, grants 4 Block and deals 10 damage (14 upgraded). Submerge doubles that damage.

Shark starts with four Jaw Snaps, four Pelagic Guards, Deep Dive and **Rushing Jaws** (9 damage and 1 Weak, 13 damage upgraded). No starter creates Bites. **Taste of Iron** is the only card that lets you **Transform** a card in your hand into a **Bite** for this combat. Click a glowing card in hand or press its number (0 for the tenth card). The Bite indicator shows current base damage once you have a source of Bites. Bite costs 0 Energy, starts at 4 damage, draws 1 card and Exhausts. Each play adds 1 damage to all your Bites, including exhausted and future copies. Creating or retrieving a Bite leaves its damage unchanged. In co-op, each Shark tracks their own Bites.

* **Taste of Iron** costs 0 Energy and transforms a card. Its upgrade draws 1 before you choose.
* **Blood Trail** adds 2 Bites (3 upgraded) to your discard pile and Exhausts.
* **Red Wake**, **Coral Cut** and **Blood Current** each add one Bite to your discard pile after dealing damage, blocking or drawing cards.
* **Circling Teeth** adds a Bite to your discard pile at the start of each turn. Discarded Bites enter the draw pile on the next reshuffle.
* **Blood in the Water** heals you for 1 HP each time you play a Bite. An echoed hit counts as part of the same play.
* **Hunting Run** gains 3 damage per Bite played this combat. **Thrash** gains 2 per Bite against every enemy.
* **Feeding Time** costs 3 Energy (2 upgraded), returns exhausted Bites to your hand, then Exhausts. Any that exceed the 10-card limit stay exhausted.
* **Dredge** costs 2 Energy (1 upgraded). Exhaust your draw pile, then fill your hand with random cards from the entire Exhaust pile. Dredge itself Exhausts afterward.
