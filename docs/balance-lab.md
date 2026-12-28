# Lion Slayer balance lab

Run from the project root with Python 3 and a Godot 4 editor binary on PATH. Import the game once before starting. Use a new filename for each output. The runner copies scripts into disposable projects, redirects profiles and saves there, and uses the game's combat methods. No live game or LAN session is required.

## Quick start

```sh
python3 tools/verify_balance.py
python3 tools/balance.py solve --all-heroes --workers 3 --nodes 10000 \
  --output playtest/openings.json --report playtest/openings.html
```

Open the HTML locally and expand a row for the recommended order and alternative openings. The JSON has the complete best line for each explored opening. Player, hand and target indices in JSON and commands start at zero. Displayed slot numbers start at one. A hand index always refers to the hand **after** all preceding plays.

## Take a snapshot and try alternatives

```sh
python3 tools/balance.py solve --hero tiger --at-fight 3 --play end \
  --save playtest/fight.bin --output playtest/turn-two.json
python3 tools/balance.py solve --load playtest/fight.bin --turns 2 \
  --search uct --nodes 20000 --report playtest/lookahead.html
python3 tools/balance.py solve --hand tiger_strike tiger_defend tiger_strike \
  --enemies lioness_scout caracal_leaper --play 0.0.1 0.0.-1
```

The first command follows the solo bot into its third combat, ends the first turn, saves the next decision, then solves it. The second reloads the same position in a new process. The third is a constructed hand. It attacks the second enemy then plays the new first card, an untargeted Defend. Use `-1` for self and area effects. Entering a numbered fight requires surviving that far.

Checkpoints cover stable simulator decisions. They preserve the campaign map, histories, permanent deck, edits and counters, discoveries, room offers, gameplay and shuffle random streams, player hands and ordered piles, reserve cards, temporary effects, companion, enemy intentions, phase transitions, party state and prior campaign measurements. Restoring a room recreates the nodes and signals before restoring the saved values. Search mutations are rolled back even when the search hits its budget. Inventory stays intact. Potions are excluded from the action space and the bot's buying, claiming, trading and use decisions.

Use checkpoints only with the same scripts and Godot version. They are separate from Continue Run. They do not capture UI animations, an unfinished picker, a live socket session, or time spent looking at a menu. The test harness gives shuffles their own seeded stream so graphics cannot perturb them. A seed from an older simulation or the desktop game can therefore produce a different draw order.

## Reading combat results

- **Exact search** recursively plays affordable legal cards against every legal target and tries ending at every position. The horizon includes the enemy reply. A position key includes ordered piles, mutable run and fighter data, both random streams, and remaining budgets. A cache entry stores the best continuation and is local to one solve. Diagnostic logs and statistics are restored separately.
- **Complete** means the fixed seeded position was searched to the requested turn horizon without cutting off legal lines. It does not cover other shuffles, maps or enemy rolls. The defaults are one turn, 24 plays and 5,000 transitions. If a budget binds, the best line is provisional. Depth-first search can favor the first branches under a small budget.
- **Sampled search** uses `--search uct` for Monte Carlo tree search. It explores unseen actions, samples continuations with a private generator and balances visits against prior scores. It returns the best witnessed line. Its visit counts are neither win rates nor probabilities. Both search methods have full knowledge of the simulated draw order.
- **Objectives** include `balanced`, `damage`, `block`, `survival`, `energy` and `chain`. Balanced heavily favors victory, then earlier victory, and trades one allied HP for 1.5 enemy HP. Damage measures net enemy HP removed including reserve phases. Survival uses total remaining HP including companions and penalizes a fallen hero. Block, chain and energy use the final pre-commit values or the winning play. Separate peak fields cover all visited prefixes. Stress objectives can prefer a losing line.
- **Co-op** uses the real host rules with local seats, shared enemies and private hands. Search interleaves plays across the party and commits a joint end turn. It omits network latency, readiness cancellation and full multiplayer map progression. The existing LAN checks cover synchronization separately.

```sh
python3 tools/balance.py solve --hero chimp --allies tiger eagle wolf \
  --turns 2 --search uct --nodes 15000 --report playtest/party.html
```

## Branch a campaign

```sh
python3 tools/balance.py campaign --branch reward --save playtest/offer.bin \
  --output playtest/cards.json
python3 tools/balance.py campaign --load playtest/offer.bin --branch reward \
  --policy simple --output playtest/other-player.json
python3 tools/balance.py campaign --branch blessing --catalog --limit 8 \
  --report playtest/kazi.html
python3 tools/balance.py campaign --branch map reward --limit 16 \
  --runs 5 --workers 3 --cache playtest/jobs --output playtest/routes.json
```

The runner seeks each named decision in sequence. For each legal alternative it restores the parent checkpoint, takes that option and proceeds to the next requested decision. After that it follows one policy to victory or defeat. The leaf limit applies per hero and seed. Check each path for decisions actually reached. A death before the requested room can leave the path empty. The first matching checkpoint is saved only if reached.

- `blessing` uses actual offers unless `--catalog` requests the giver's eligible catalogue. One target selection per option comes first, followed by other edit targets within budget. Kazi has eight choices. Set `--floor` to begin looking later in the run.
- `reward` takes each offered card or skips, claiming an accompanying relic. `chest` takes each relic or skips. `rest` compares healing, revival, upgrades and leaving where legal.
- `map` branches on accessible destinations. `event` compares enabled non-potion options and lets the bot handle follow-up picks. `shop` compares one affordable card, relic, removal or leaving, then exits. The claw and arbitrary purchase sequences are outside this branch set.
- `--policy heuristic` uses the regular visible-hand bot. `simple` plays the first affordable card against the first enemy. `solver` uses the selected perfect-information search. Try `--policy solver --search uct --nodes 100` before increasing the per-decision budget. These policies change combat choices. Branch explicitly to examine choices the drafting bot tends to ignore.

For the opening blessing, the bot prefers Ivory Carving for its upgrade and immediate 4 Max HP. This ranking predates the change to a one-time reward. It usually takes Splintered Tusk next. Wolf and Chimpanzee prefer Kazi’s Tusk over Splintered Tusk, and Anteater ranks Splintered Tusk last. The remaining order is Kazi’s Tusk, Ancient Footprints, Travel Light, Ivory Shield, Golden Seed and Plains Drum. This affects automatic picks only. Explicit blessing branches still use the chosen option. Later acts use the regular blessing scores. Compare openings on matching offers and seeds, since the bot's first choice can change the rest of a run.

The campaign runner allows 300 turns per combat so long defensive fights can finish. The per-turn action limit remains 80. To reproduce a long Shed campaign, run `python3 tools/run_playtest.py playtest/shed-long.jsonl --hero python --difficulty Slayer --policy 2 --start-index 912849 --runs-per-hero 1` with a fresh output path.

The campaign bot lowers its draft threshold while holding Living Deck to account for permanent HP gains. The heuristic estimates the value of delayed legendary effects and free follow-ups, counting only the allowed number of picks from a generated batch. It re-evaluates the hand after each play. These estimates can miss interactions, especially when a setup consumes the last available energy. Compare runs using the same bot revision and check both acquisition and actual plays before interpreting the results as evidence about an item.

Compare within a seed and use fresh seeds for confirmation. Different choices can lead to different random calls later in a run. For balance conclusions count eligible seeds, wins gained and lost, and where the runs diverged. Do not count sibling branches as independent campaigns.

## Compare combinations and hunt for outliers

```sh
python3 tools/balance.py lab --hero eagle --act 5 --enemies boss_lion_emperor \
  --hand eagle_strike eagle_defend eagle_strike eagle_defend \
  --items wind_feather sky_ring dive_bomb eagle_strike+ --pairs \
  --goal damage --report playtest/pairs.html
python3 tools/balance.py lab --all-heroes --pool cards --nodes 10000 \
  --workers 4 --goal damage --output playtest/coverage.json
python3 tools/balance.py hunt --hero tiger --goal damage --generations 6 \
  --population 8 --nodes 1500 --output playtest/hunt.json
python3 tools/balance_report.py playtest/summary.html playtest/coverage.json playtest/hunt.json
```

A card replaces a fixed hand slot. A relic enters before combat. Pair testing compares the base, each individual change in its actual slot and the two together. The interaction is the joint score minus both individual scores plus the baseline. Check all four searches completed before interpreting that number. Use `--pool cards` for normal reward pools, `--pool relics` for eligible ordinary relics, or list explicit IDs. Append `+` for an upgraded card.

The hunter mutates high-scoring hands, retaining up to four leading variants per generation. It uses reward cards by default. Supply a mixed `--items` list to include relics. These are synthetic stress scenarios. Confirm promising combinations in naturally obtained decks. A large score or a long chain alone does not prove an infinite loop or a balance problem.

Use `--cache` to resume a batch at completed hero/seed boundaries. Cache keys include the instrumented scripts, engine and simulation settings. Reuse the cache directory with a new output filename. A single interrupted search starts over. The per-job timeout defaults to 240 seconds. Pair sweeps grow quadratically, so test a small list first. Keep historical results from before potion exclusion and the Climb/Soar bot updates separate from current results.
