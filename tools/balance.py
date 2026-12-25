#!/usr/bin/env python3
"""Offline Lion Slayer balance lab. All Godot work runs in disposable projects."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import tempfile

import run_playtest as runner

HERE = Path(__file__).resolve().parent / 'balance'


def replace_once(source, before, after, count=1):
    if source.count(before) != count:
        raise RuntimeError(f'Balance adapter needs review for {before!r}')
    return source.replace(before, after)


def prepare(project):
    if not runner.prepare(project):
        raise RuntimeError('Import the Godot project first')
    shutil.copytree(HERE, project / 'tools/balance', ignore=shutil.ignore_patterns('.gdignore','*.py','__pycache__'))
    runner.edit(project, 'project.godot', lambda s: s + '\n[threading]\nworker_pool/max_threads=1\n')
    # Godot's global RNG cannot be checkpointed. Give shuffles a separate
    # restorable stream, independent of animation, UI and gameplay draws.
    def streams(src):
        src = replace_once(src, 'rng.seed = OS.get_environment("LION_PLAYTEST_SEED").to_int()',
                           'rng.seed = OS.get_environment("LION_PLAYTEST_SEED").to_int()\n\tshuffle_rng.seed = rng.seed ^ 0x53554c')
        return replace_once(src, 'pool.shuffle()', 'lab_shuffle(pool)') + """
var shuffle_rng := RandomNumberGenerator.new()

func lab_shuffle(cards: Array) -> void:
	for i in range(cards.size()-1,0,-1):
		var j := shuffle_rng.randi_range(0,i)
		var tmp = cards[i]
		cards[i] = cards[j]
		cards[j] = tmp
"""
    runner.edit(project, 'scripts/core/RunState.gd', streams)

    def combat(src):
        src = replace_once(src, 'draw_pile.shuffle()', 'run_state.lab_shuffle(draw_pile)', 2)
        # The campaign adapter already removes enemy delays. A trial must
        # resolve victory effects but never start a deferred room transition.
        guard = 'if get_tree().get_meta("searching", false): return'
        src = replace_once(src, '\n\t\t_finish_victory()\n', '\n\t\t_finish_victory()\n\t\t' + guard + '\n')
        text = '_show_turn_banner("DEFEATED")'
        src = replace_once(src, text, guard + '\n\t\t' + text)
        return src
    runner.edit(project, 'scripts/combat/CombatScreen.gd', combat)
    runner.edit(project, 'scripts/core/AudioManager.gd', lambda s: runner.strip_presentation(s, ('bloodmoon',)))
    # Require a new snapshot after any changes to rules, harness or engine.
    version = hashlib.sha256()
    for file in sorted(project.rglob('*.gd')):
        version.update(str(file.relative_to(project)).encode())
        version.update(file.read_bytes())
    return version.hexdigest()


def execute(job, engine):
    with tempfile.TemporaryDirectory(prefix='lion-balance-') as scratch:
        project = Path(scratch)
        schema = prepare(project) + '-' + engine
        cache = None
        if job["cache"]:
            # Only publish finished jobs, keyed by the rules and all search inputs.
            key = {k:v for k,v in job.items() if k not in ('cache','output','report','runs','workers','timeout')}
            digest = hashlib.sha256((schema + json.dumps(key, sort_keys=True)).encode()).hexdigest()
            cache = Path(job['cache']) / (digest + '.json')
            if cache.exists():
                return json.loads(cache.read_text())
        output = project / 'results.json'
        env = dict(os.environ, LS_SCHEMA=schema, LS_CONFIG=json.dumps(job),
                   LS_RESULT=str(output), LION_PLAYTEST_POTIONS='no')
        p = subprocess.run([job['godot'], '--headless', '--path', str(project),
                            '--disable-render-loop', '--fixed-fps', '1000',
                            '--script', 'res://tools/balance/driver.gd'],
                           capture_output=True, text=True, env=env, timeout=job['timeout'])
        log = p.stdout + p.stderr
        if p.returncode or 'ERROR:' in log or not output.exists():
            raise RuntimeError(log[:3500] + (log[-600:] if len(log) > 3500 else ''))
        result = json.loads(output.read_text())
        result.update(schema=schema, mode=job['mode'])
        result.setdefault('seed', job['seed'])
        if cache:
            cache.parent.mkdir(exist_ok=True, parents=True)
            with tempfile.NamedTemporaryFile(mode='w',dir=cache.parent,delete=False) as stream:
                json.dump(result,stream)
            os.replace(stream.name,cache)
        return result


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('mode', choices=['check','solve','campaign','lab','hunt'])
    p.add_argument('--godot', default='godot')
    p.add_argument('--hero', choices=runner.HEROES, default='tiger')
    p.add_argument('--all-heroes', action='store_true')
    p.add_argument('--allies', nargs='+', choices=runner.HEROES, default=[])
    p.add_argument('--difficulty', choices=['Explorer','Slayer','Legend'], default='Slayer')
    p.add_argument('--act', type=int, choices=range(1,6), default=1)
    p.add_argument('--enemies', nargs='+', default=[])
    p.add_argument('--seed', type=int, default=824701)
    p.add_argument('--runs', type=int, default=1)
    p.add_argument('--workers', type=int, default=1)
    p.add_argument('--turns', type=int, default=1)
    p.add_argument('--depth', type=int, default=24, help='Maximum card plays across the horizon')
    p.add_argument('--nodes', type=int, default=5000)
    p.add_argument('--goal', choices=['balanced','damage','block','survival','energy','chain'],default='balanced')
    p.add_argument('--hand',nargs='+',default=[])
    p.add_argument('--relics',nargs='+',default=[])
    p.add_argument('--at-fight',type=int,default=0,help='Solve a natural campaign encounter by number')
    p.add_argument('--play',nargs='+',default=[],help='Execute player.handSlot.target tokens or end before saving')
    p.add_argument('--branch', nargs='+', choices=['blessing','map','rest','shop','event','chest','reward'], default=[])
    p.add_argument('--floor', type=int, default=1)
    p.add_argument('--policy', choices=['heuristic','simple','solver'],default='heuristic')
    p.add_argument('--catalog', action='store_true', help='Compare every eligible blessing of the selected giver')
    p.add_argument('--limit',type=int,default=12,help='Campaign leaf budget')
    p.add_argument('--search', choices=['exact','uct'],default='exact')
    p.add_argument('--items',nargs='+',default=[],help='Card IDs (+ to upgrade) or relic IDs')
    p.add_argument('--pool',choices=['cards','relics'])
    p.add_argument('--pairs',action='store_true')
    p.add_argument('--generations',type=int,default=4)
    p.add_argument('--population',type=int,default=8)
    p.add_argument('--save',type=Path)
    p.add_argument('--load',type=Path)
    p.add_argument('--output',type=Path)
    p.add_argument('--cache',type=Path,help='Reuse finished jobs in this directory on restart')
    p.add_argument('--report',type=Path,help='Write a standalone HTML dashboard')
    p.add_argument('--timeout',type=int,default=240)
    a = p.parse_args()
    if a.at_fight<0 or (a.at_fight and (a.load or a.enemies or a.hand or a.relics or a.allies)):
        p.error('--at-fight starts a natural solo campaign')
    if a.mode!='solve' and (a.at_fight or a.play):
        p.error('--at-fight and --play require solve')
    if any(not re.fullmatch(r'end|[0-3]\.\d+\.(-1|\d+)',token) for token in a.play):
        p.error('Use zero-based player.slot.target, e.g. 0.1.0 or 0.0.-1 for an untargeted card')
    if a.cache and (a.load or a.save):
        p.error('Checkpoint operations cannot be cached')
    if (a.branch or a.catalog) and a.mode!='campaign':
        p.error('Use --branch and --catalog with campaign')
    if a.catalog and 'blessing' not in a.branch:
        p.error('Use --catalog with --branch blessing')
    if a.mode=='check' and (a.allies or a.all_heroes):
        p.error('check runs a fixed roster')
    if not (1 <= a.turns <= 10 and 1 <= a.depth <= 60 and a.nodes >= a.turns):
        p.error('Use 1–10 turns, 1–60 card plays and at least one node per turn')
    if min(a.runs,a.workers,a.timeout)<1 or len(a.hand)>10 or len(a.allies)>3:
        p.error('Positive counts, up to 10 cards and up to 3 allies are supported')
    if a.mode=='lab' and not (a.pool or a.items):
        p.error('lab requires --pool or --items')
    if min(a.limit,a.floor,a.generations,a.population)<1 or len(a.branch)>10:
        p.error('Use positive limits and up to ten branching decisions')
    if a.load and (a.mode not in ('campaign','solve') or a.runs!=1 or a.all_heroes):
        p.error('Load a single campaign or solve position')
    if a.mode=='campaign' and (a.allies or a.hand or a.enemies or a.relics):
        p.error('Campaigns use natural solo starts. Custom scenarios support solve, lab and hunt.')
    if a.save and a.mode not in ('campaign','solve'):
        p.error('Use --save with solve or campaign')
    if a.save and (a.save.exists() or a.runs!=1 or a.all_heroes):
        p.error('Choose a new snapshot path for a single run')
    if a.load and not a.load.is_file():
        p.error('Missing snapshot')
    files = [f.resolve() for f in (a.save,a.output,a.report) if f]
    if any(f.exists() for f in files) or len(set(files)) != len(files):
        p.error('Choose distinct, new output paths')
    for f in files:
        f.parent.mkdir(exist_ok=True,parents=True)
    config = vars(a).copy()
    for key in ('save','load','output','report','cache'):
        config[key] = str(config[key].resolve()) if config[key] else ''
    engine = subprocess.check_output([a.godot,'--version'],text=True).strip()
    jobs = [dict(config,hero=h,seed=a.seed+7919*i) for i in range(a.runs)
            for h in (runner.HEROES if a.all_heroes else [a.hero])]
    with ThreadPoolExecutor(max_workers=a.workers) as pool:
        results = list(pool.map(lambda j:execute(j,engine),jobs))
    payload = dict(engine=engine, settings=config, results=results)
    if a.report:
        from balance_report import render
        render(payload,a.report)
        print(a.report)
    if a.output:
        a.output.parent.mkdir(exist_ok=True,parents=True)
        a.output.write_text(json.dumps(payload,indent=2,ensure_ascii=False))
        print(a.output)
    elif not a.report:
        print(json.dumps(results,indent=2,ensure_ascii=False))

if __name__ == '__main__':
    main()
