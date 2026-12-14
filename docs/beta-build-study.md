# Lion Slayer • Beta build assessment

13 December 2026 · Godot 4.7.2 · Game revision `c841d18` · 13,300 solo campaigns

**Every character has three intended builds. The open drafts rarely produce three equally visible options.** There are ten expansion cards per build plus the original card pool. Some of the best performers when played independently were nearly invisible to the open bot. The first balance pass should separate draft problems from combat problems.

**Nine of 21 builds led fewer than 5% of their hero’s open decks at Act 3.** Every hero had at least one such build. Five percent is a descriptive cutoff for this review. Of 2,800 open starts, 106 ended before the snapshot, 417 had mixed decks, and 110 had no clear build. A clear lead can still include substantial support from other builds.

Open wins fell from 680/700 on Explorer to 675/700 on Hunter, 643/700 on Slayer and 445/700 on Legend. On Legend, 200 of 255 open defeats came in Act 5. Test the late game separately from the first four acts. Earthen Armor is worth a specific review. It won 97/100 targeted Legend runs compared with 33/100 for Forage.

## What the bot chose

Each difficulty shows wins out of 100 starts per character. The last four columns pool the four levels. The lead share is calculated among decks that survived to the first Act 3 fight. Mixed and unclear are counts. The bot got no bonus for a particular build in these games.

| Hero | Explorer | Hunter | Slayer | Legend | Reached Act 3 | Most common lead | Mixed | Unclear |
|---|---:|---:|---:|---:|---:|---|---:|---:|
| Tiger | 98 | 97 | 87 | 50 | 389 | Bleed 60.4% | 78 | 23 |
| Chimp | 92 | 92 | 94 | 85 | 367 | Climb 96.7% | 5 | 1 |
| Eagle | 100 | 96 | 91 | 54 | 398 | Soar 73.4% | 42 | 6 |
| Shark | 99 | 99 | 93 | 49 | 396 | Submerge 78.0% | 66 | 7 |
| Wolf | 100 | 100 | 93 | 66 | 398 | Pack Swarm 63.6% | 36 | 1 |
| Anteater | 100 | 100 | 100 | 74 | 396 | Earthen Armor 41.9% | 144 | 26 |
| Dog & Cat | 91 | 91 | 85 | 67 | 350 | Dog Guard 61.1% | 46 | 46 |

## Which builds won

- **Open W/N** counts eventual wins over the number of open decks led by that build at Act 3 across all levels. A dash means it never led. A tiny sample such as 1/1 tells us very little. These results exclude early losses and depend on difficulty mix.
- **Active** counts open decks with at least three distinct cards from this build played and retained by Act 3. Multiple builds can be active together. A deck can also lead with two distinct cards.
- **Explorer through Legend** show wins out of 100 starts when the bot favored the named build. These include early defeats and games where the intended build never formed.
- **Slayer lead** counts how often the target actually led by Act 3 out of those 100 starts. **Restricted** repeats the same Slayer seeds while declining optional cards exclusive to other builds. The two restricted columns show victories and leads out of 100.
- **Lost / gained** compares matched Slayer outcomes. The first count is wins that became losses under the restriction. The second is losses that became wins.

| Hero | Build | Open W/N | Active | Explorer | Hunter | Slayer | Legend | Slayer lead | Restricted wins | Restricted lead | Lost / gained |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Tiger | Bleed | 196/235 | 218 | 98 | 97 | 92 | 44 | 97 | 99 | 99 | 0 / 7 |
| Tiger | Strength | 39/45 | 44 | 99 | 94 | 63 | 22 | 78 | 61 | 98 | 24 / 22 |
| Tiger | Vulnerable | 8/8 | 44 | 99 | 97 | 86 | 32 | 64 | 71 | 94 | 25 / 10 |
| Chimp | Climb | 351/355 | 357 | 89 | 89 | 78 | 65 | 83 | 70 | 77 | 9 / 1 |
| Chimp | Poison | 6/6 | 48 | 99 | 98 | 99 | 90 | 49 | 71 | 96 | 29 / 1 |
| Chimp | Shivs | — | 14 | 95 | 95 | 91 | 66 | 24 | 58 | 79 | 40 / 7 |
| Eagle | Soar | 245/292 | 338 | 100 | 93 | 58 | 23 | 99 | 67 | 98 | 10 / 19 |
| Eagle | Feathers | 1/1 | 3 | 100 | 100 | 95 | 81 | 19 | 100 | 98 | 0 / 5 |
| Eagle | Gales | 51/57 | 166 | 100 | 97 | 92 | 66 | 73 | 84 | 100 | 15 / 7 |
| Shark | Submerge | 262/309 | 354 | 98 | 98 | 88 | 43 | 96 | 72 | 97 | 23 / 7 |
| Shark | Bleed | 7/8 | 39 | 100 | 99 | 89 | 39 | 77 | 85 | 100 | 13 / 9 |
| Shark | Armor & Thorns | 5/6 | 76 | 100 | 100 | 96 | 65 | 47 | 98 | 100 | 2 / 4 |
| Wolf | Pack Swarm | 227/253 | 379 | 100 | 99 | 83 | 48 | 98 | 75 | 99 | 21 / 13 |
| Wolf | Pack Burst | 97/108 | 342 | 100 | 100 | 85 | 44 | 61 | 36 | 99 | 55 / 6 |
| Wolf | Rapid Attacks | — | 0 | 100 | 100 | 97 | 68 | 4 | 99 | 99 | 1 / 3 |
| Anteater | Forage | 45/48 | 162 | 95 | 95 | 84 | 33 | 91 | 20 | 73 | 67 / 3 |
| Anteater | Blood Price | 11/12 | 20 | 100 | 99 | 92 | 54 | 77 | 56 | 85 | 37 / 1 |
| Anteater | Earthen Armor | 156/166 | 264 | 99 | 99 | 99 | 97 | 98 | 99 | 99 | 0 / 0 |
| Dog & Cat | Follow-ups | 8/8 | 9 | 94 | 94 | 88 | 54 | 61 | 48 | 75 | 42 / 2 |
| Dog & Cat | Cat Ambush | 35/36 | 42 | 99 | 98 | 86 | 42 | 92 | 44 | 100 | 44 / 2 |
| Dog & Cat | Dog Guard | 204/214 | 157 | 95 | 95 | 90 | 84 | 91 | 86 | 87 | 6 / 2 |

## What to test next

**Tiger** — Bleed led 235 decks. Strength and Vulnerable won 61 and 71 restricted games respectively. Test a cheap way to apply Vulnerable before Execution Maul, and make the Strength payoff on multi-hit cards clearer.

**Chimp** — Climb led 355 of 367 decks. Shared cards such as High Branch feed Shivs while dodging. Test one early Shiv defense and let the bot value the delayed damage from Poison before increasing its numbers.

**Eagle** — Feathers led once in 398 open decks and won all 100 restricted Slayer games. Those 100 games produced 16,781 Wind Feather plays, compared with 394 in open Slayer games. Teach the bot to value the free attacks and Block from Wind Feathers before changing the cards.

**Shark** — Armor & Thorns led only six open decks but won 98 restricted Slayer games. Show the bonus on Reef Charge when Thorns is active. Check whether players see this route early enough.

**Wolf** — Swarm and Burst appeared together in 388 of 398 decks. Rapid Attacks led just 4 of 100 targeted Slayer decks yet won 99 restricted games. Keep its damage steady. Burst lost 62 restricted runs at the final boss. Test a small source of Pack on a Burst card so it can set up its own attacks.

**Anteater** — Forage won 84 Slayer games with flexible picks and 20 restricted. Of the 80 losses, 49 came in Acts 2 and 3. Try a modest damage payoff for exhausting food, capped once per turn. Test Earthen Armor separately. It won 97 of 100 targeted Legend games.

**Dog & Cat** — All 100 restricted Cat Ambush runs reached the final boss and 56 lost there. Test a late payoff for repeated Cat attacks and reward extended alternation specifically in Follow-ups. Keep Dog Guard as the defensive path.

## How the study works

The 100 starting seeds for each group are `824701 + 7919 × i` for i from 0 through 99. The same seeds recur across heroes, difficulties and strategies. Decisions can change later draws, offers and routes. The total measures workload. It does not represent 13,300 independent seeds. The five-act campaign ends at defeat or a surviving floor 66 victory with all five bosses defeated. A simultaneous knockout counts as a loss.

The bot played 2,800 open campaigns, 8,400 with a build preference and 2,100 restricted Slayer campaigns. The existing pilot's build lists include some general support cards. A preference affects picks, upgrades and plays. Open drafting removes those bonuses. The bot still scores area damage and Pack highly and misses some conditional and token payoffs. This study measures one automated player. Human preferences may differ. A few wins either way in 100 attempts are a weak basis for changing a card.

For classification we used the expansion tags and [audited original cards](../tools/build_families.json). Starter cards, generated tokens, generic support and neutral cards do not define a build. Each tagged copy in the snapshot is worth one point divided among its tags. A lead needs at least three tagged copies overall, at least half the points, a strict lead, and two different cards in that family already played and still owned. Without a lead, decks with three tagged copies and two played cards in each of two families count as mixed. Other surviving decks are unclear. The same shared card can count toward activity in both families. This checks the intended 21 builds and their overlaps. It may miss new strategies outside those labels.

Restrictions keep normal offers, starters, shared cards, general support, forced gifts and transformations. The bot can skip or buy fewer cards, which also affects deck size and Anteater's health. Large gaps are reasons to inspect the build, with no guarantee that a missing synergy caused the whole difference. The study left relics, Slash, encounters and gameplay rules unchanged.

## Reproduce

Run after importing the game in Godot. Use an empty folder per study. Reduce the worker count for a smaller machine. A quick check can use the same `--count 3` on all three commands.

```sh
python3 tools/build_study.py playtest/beta-study/runs --workers 6
python3 tools/build_study.py playtest/beta-study/focus --focus-only --workers 6
python3 tools/analyze_builds.py playtest/beta-study
```

The analyzer validates group sizes, ordered seeds, policies, outcomes and snapshots. It writes five CSVs to `playtest/beta-study/report`. The raw logs and individual runs stay local.

| CSV | Contents |
|---|---|
| results | Wins, Act 3 reach, lead and activity counts by policy. Paired flips for restricted runs. |
| campaigns | Starting seed, outcome, final act and floor, lead at Act 3 and at the end, decks, distinct cards used by family and token use. |
| open | Wins and sample sizes for each Act 3 lead, mixed, unclear and early loss group by difficulty. |
| overlap | Open decks with two distinct cards played and retained in each named family, even when one leads. |
| cards | Open combat and boss reward offers and selections over the whole run. Midpoint counts include cards acquired by any means and exclude starters. |
