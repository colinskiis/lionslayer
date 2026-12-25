#!/usr/bin/env python3
"""Run seeded campaign playtests in an isolated headless copy of Lion Slayer."""

import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
HEROES = ("tiger", "chimp", "eagle", "shark", "wolf", "anteater", "duo", "armadillo", "python")


def edit(project, filename, transform):
    path = project / filename
    original = path.read_text()
    updated = transform(original)
    if original == updated:
        raise RuntimeError(f"No instrumentation applied to {filename}")
    path.write_text(updated)


def strip_presentation(source, names):
    for name in names:
        pattern = rf"(^((?:static )?func {name}\([^\n]*\) -> void:)\n)(?:\t[^\n]*\n|\n)+"
        source, count = re.subn(pattern, r"\1\tpass\n\n", source, flags=re.MULTILINE)
        if count != 1:
            raise RuntimeError(f"Expected one presentation method named {name}")
    return source


def prepare(project):
    for name in ("scripts", "scenes"):
        shutil.copytree(ROOT / name, project / name)
    (project / "assets").symlink_to(ROOT / "assets", target_is_directory=True)
    shutil.copy2(ROOT / "project.godot", project)
    (project / "tools").mkdir()
    shutil.copy2(ROOT / "tools/playtest_campaign.gd", project / "tools")

    # Keep all production save access inside the temporary project.
    edit(project, "project.godot", lambda src: src.replace(
        'config/name="Lion Slayer"', 'config/name="Lion Slayer Playtest"'))
    for filename in ("Compendium", "RunState", "AudioManager"):
        edit(project, f"scripts/core/{filename}.gd", lambda src: src.replace(
            "user://", "res://isolated_saves/"))
    (project / "isolated_saves").mkdir()

    # Seed both RNG sources. Keep Godot's shuffle and all gameplay rules intact.
    edit(project, "scripts/core/RunState.gd", lambda src: src.replace(
        "rng.randomize()", 'rng.seed = OS.get_environment("LION_PLAYTEST_SEED").to_int()', 1))

    # Preserve an asynchronous boundary before combat results change screens.
    def accelerate_combat(src):
        src = strip_presentation(src, (
            "_refresh_all_ui", "_animate_card_discard", "_animate_card_exhaust",
            "_animate_card_power", "_pulse_control", "_show_turn_banner",
            "_animate_energy_change", "_shake_arena",
        ))
        src = src.replace("\t\t\t_newly_drawn_cards.append(c)\n", "")
        src = src.replace("await _victory_sequence(generation)",
                          "for member in teammates: member._finish_victory()\n\t\t_finish_victory()\n\t\tawait get_tree().process_frame")
        enemy_turn, end_checks = src.split("func _check_combat_end()", 1)
        enemy_turn = re.sub(
            r"(?m)^([\t]+)if hits > 1:\n\1\tawait[^\n]*\n\1\tif generation[^\n]*\n\1\t\treturn\n",
            "", enemy_turn)
        enemy_turn = re.sub(
            r"(?m)^([\t]+)await get_tree\(\).create_timer[^\n]*\n\1if generation[^\n]*\n\1\treturn\n",
            r"\1pass\n", enemy_turn)
        src = enemy_turn + "func _check_combat_end()" + end_checks
        src = re.sub(r"\bawait get_tree\(\).create_timer\([\d.]+\).timeout",
                     "await get_tree().process_frame", src)
        return src

    edit(project, "scripts/combat/CombatScreen.gd", accelerate_combat)
    edit(project, "scripts/combat/CombatVFX.gd",
         lambda src: strip_presentation(src, ("spawn_on", "march")))
    def accelerate_view(src):
        src = strip_presentation(src, (
            "spawn_floating_text", "play_block_flash", "play_attack_lunge",
            "play_roar_anim", "play_hit_flash", "update_ui", "play_shed", "_build_ui",
            "update_intent_display", "show_bloodmoon",
        ))
        # Preserve the two cosmetic draws (breathing and rig phase) so the
        # seeded shuffle stream stays aligned with the original test harness.
        src = src.replace('_intent_panel.visible = false', 'pass')
        src = src.replace('\t_build_ui(', '\trandf()\n\trandf()\n\t_build_ui(')
        src = src.replace('\t_rig.setup(UITheme.load_tex(GameData.ART_ENEMY + "lion_cub_fallen.png"), 150, 142, true, true)\n\t_rig.set_process(false)\n\t_rig.queue_redraw()', '\trandf()')
        return src.replace('func show_bloodmoon() -> void:\n\tpass', 'func show_bloodmoon() -> void:\n\trandf()')

    edit(project, "scripts/combat/FighterView.gd", accelerate_view)
    edit(project, "scripts/combat/CombatScreen.gd", lambda src: strip_presentation(src, (
        "_set_atmosphere",
    )))
    edit(project, "scripts/ui/UITheme.gd", lambda src: re.sub(
        r"static func load_tex\(path: String\) -> Texture2D:.*?const WILD_RELICS",
        "static var blank := PlaceholderTexture2D.new()\nstatic func load_tex(path: String) -> Texture2D:\n\tblank.size = Vector2(1200, 1200)\n\treturn blank\n\nconst WILD_RELICS",
        src, flags=re.S))
    edit(project, "scripts/core/AudioManager.gd",
         lambda src: strip_presentation(src, ("play", "set_act_music", "_ready")))
    edit(project, "scripts/screens/MapScreen.gd",
         lambda src: strip_presentation(src, ("refresh_map",)))

    # The policy uses card_data, not the card artwork or the HUD. Avoid rebuilding
    # hundreds of UI controls per room. Keep the real screen callbacks and rules.
    edit(project, "scripts/ui/TopHUD.gd", lambda src: strip_presentation(src, ("refresh", "_on_relic_triggered")))
    edit(project, "scripts/ui/CardWidget.gd", lambda src: strip_presentation(src, (
        "set_card_width", "refresh", "_build_ui", "_apply_frame_glow",
    )))
    edit(project, "scripts/core/Compendium.gd", lambda src: strip_presentation(src, ("save_data",)))
    edit(project, "scripts/combat/FighterRig.gd", lambda src: strip_presentation(src, ("_process",)))
    edit(project, "scripts/core/AudioManager.gd", lambda src: strip_presentation(src, (
        "start_encounter", "finish_run",
    )))

    # Tag live buttons so the policy can score the actual choices offered.
    edit(project, "scripts/screens/BlessingScreen.gd", lambda src: src.replace(
        "btn.accessibility_name = opt.label", 'btn.set_meta("playtest_option", opt)\n\tbtn.accessibility_name = opt.label'))
    edit(project, "scripts/screens/EventScreen.gd", lambda src: src.replace(
        "btn.text = choice[\"label\"]", 'btn.set_meta("playtest_option", choice)\n\t\tbtn.text = choice["label"]'))

    cache = ROOT / ".godot"
    if (cache / "imported").is_dir() and (cache / "global_script_class_cache.cfg").is_file():
        (project / ".godot").mkdir()
        (project / ".godot/imported").symlink_to(cache / "imported", target_is_directory=True)
        for name in ("global_script_class_cache.cfg", "uid_cache.bin"):
            if (cache / name).exists():
                shutil.copy2(cache / name, project / ".godot" / name)
        return True
    return False


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="New JSON Lines file for completed runs")
    parser.add_argument("--godot", default="godot")
    parser.add_argument("--difficulty", choices=["Explorer", "Slayer", "Legend"], default="Explorer")
    parser.add_argument("--policy", choices=["rotate", "open", "1", "2", "3", "4", "5"], default="rotate",
                        help="Rotate builds, ignore theme bonuses, or prefer a fixed build by position")
    parser.add_argument("--hero", choices=HEROES)
    parser.add_argument("--runs-per-hero", type=int, choices=range(1, 101), default=20,
                        metavar="1..100")
    parser.add_argument("--start-index", type=int, default=0,
                        help="Index of the first seed and draft style (default 0)")
    args = parser.parse_args()
    if args.policy.isdigit():
        builds = json.loads((ROOT / "tools/build_families.json").read_text())
        if any(len(builds[h]) < int(args.policy) for h in ([args.hero] if args.hero else HEROES)):
            parser.error("This build index requires a compatible --hero")
    if args.start_index < 0:
        parser.error("--start-index must be nonnegative")
    output = args.output.resolve()
    if output.exists():
        parser.error(f"Output already exists: {output}")
    with tempfile.TemporaryDirectory(prefix="lionslayer-playtest-") as scratch:
        project = Path(scratch)
        has_cache = prepare(project)
        # Godot treats resource paths as relative to the project.
        command = [args.godot, "--headless", "--path", str(project)]
        if not has_cache:
            (project / "assets").unlink()
            shutil.copytree(ROOT / "assets", project / "assets")
            subprocess.run([*command, "--editor", "--import"], check=True)
        environment = dict(os.environ, LION_PLAYTEST_OUTPUT=str(output), LION_PLAYTEST_POLICY=args.policy,
                           LION_PLAYTEST_DIFFICULTY=args.difficulty,
                           LION_PLAYTEST_COUNT=str(args.runs_per_hero),
                           LION_PLAYTEST_START=str(args.start_index),
                           LION_PLAYTEST_HERO=args.hero or "")
        expected_runs = args.runs_per_hero * (1 if args.hero else len(HEROES))
        subprocess.run([*command, "--disable-render-loop", "--fixed-fps", "1000", "--script",
                        "res://tools/playtest_campaign.gd"], env=environment, check=True,
                       timeout=max(600, expected_runs * 30))
        if not output.is_file():
            raise RuntimeError("Godot did not produce playtest results")
        with output.open() as stream:
            runs = [json.loads(line) for line in stream]
        if len(runs) != expected_runs or any(
            run["outcome"] not in {"victory", "defeat"} for run in runs
        ):
            raise RuntimeError("Playtest output did not contain all completed runs")


if __name__ == "__main__":
    main()
