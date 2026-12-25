"""Build a standalone, offline comparison dashboard from balance.py JSON files."""
import argparse
import json
from pathlib import Path

TEMPLATE = Path(__file__).with_name('balance') / 'report.html'


def name(value):
    return value.replace('_', ' ').title() if value != 'duo' else 'Dog & Cat'


def actions(moves):
    for move in moves:
        if move['kind'] == 'end':
            yield 'End turn'
        else:
            target = move['target']
            suffix = f' → enemy {target+1}' if target >= 0 else ''
            yield f"P{move['player']+1} · {name(move['card'])} (slot {move['index']+1}){suffix}"


def rows(payload):
    settings = payload['settings']
    for r in payload['results']:
        common = dict(hero=name(r.get('hero','all')), seed=r['seed'], mode=r['mode'],
                      version=r['schema'][:8], level=r.get('difficulty',settings['difficulty']))
        if 'leaves' in r:
            for leaf in r['leaves']:
                choices = []
                for p in leaf['path']:
                    desc = name(p['id'])
                    if 'targets' in p:
                        desc += ' · ' + ', '.join(p['targets'])
                    if 'card' in p:
                        desc += ' · ' + p['card']
                    if p.get('replacement'):
                        desc += ' → ' + p['replacement']
                    if 'variant' in p:
                        desc += f" (option {p['variant']+1})"
                    choices.append(f"F{p['floor']} {p['room']} / {desc}")
                log = [f"Act {x['act']} · {', '.join(map(name,x['enemies']))} · {x['hp_start']} → {x['hp_end']} HP · {x['turns']} turns" for x in leaf['fights']]
                yield dict(common, name=' → '.join(choices) or ('Default route' if r['reached'] else 'Decision never reached'),
                           outcome=leaf['outcome'], measure=leaf['floor'], metric='floor', hp=leaf['hp'],
                           coverage='Budget hit' if not r['complete'] else 'Rollout',
                           detail=[f"{r['policy']} · {leaf['turns']} turns · {leaf['bosses']} bosses",
                                   'Deck · ' + ', '.join(leaf['deck']), 'Relics · ' + ', '.join(leaf['relics']),*log])
        elif 'tests' in r:
            yield dict(common,name='Verification',outcome='pass',measure=len(r['tests']),metric='checks',
                       hp=None,coverage='Checked',detail=r['tests'])
        else:
            for case in r.get('cases',[r]):
                best = case['best']
                hand = case['hand'] if 'hand' in case else sum(r['hands'],[])
                title = ' + '.join(map(name,case.get('items',[])))
                if r['mode']=='solve':
                    title = ' + '.join(map(name,r['party'])) + ' vs ' + ', '.join(map(name,r['enemies']))
                elif r['mode']=='hunt':
                    title = ' + '.join(hand+case['relics'])
                details = ['Hand · '+', '.join(map(name,hand)),
                           'Enemies · '+', '.join(map(name,r['enemies'])),
                           'Relics · '+(', '.join(map(name,settings['relics']+case.get('relics',[]))) or 'none added'),
                           f"{case['nodes']:,} actions searched · {best['damage']} net enemy HP removed · {best['block']} Block · {best['turns']} turn(s)"]
                if r['mode']=='lab' and case.get('items'):
                    diff = best['score'] - r['cases'][0]['best']['score']
                    details.append(f"Difference from control · {diff:+g} score")
                if 'interaction' in case:
                    details.append(f"Joint effect beyond both singles · {case['interaction']:+g} score")
                details.extend(actions(best['line']))
                if 'roots' in r:
                    details.append('Opening alternatives · best continuation score')
                    for v in sorted(r['roots'],key=lambda x:-x['score']):
                        details.append(f"{next(actions(v['line']))} · {v['score']:g}")
                if 'history' in r:
                    details.append('Best by generation · ' + ' → '.join(map(str,r['history'])))
                yield dict(common,name=title or 'Control hand',outcome=best['outcome'],measure=best['score'],
                           metric=settings['goal'],hp=best['party_hp'],detail=details,
                           coverage='Sampled' if settings['search']=='uct' or r['mode']=='hunt' else
                                    ('Exact' if case.get('pair_complete',case['complete']) else 'Budget hit'))


def render(payload, output):
    batches = payload if isinstance(payload,list) else [payload]
    values = [row for batch in batches for row in rows(batch)]
    text = json.dumps(values,ensure_ascii=False).replace('<','\\u003c')
    with output.open('x',encoding='utf-8') as stream:
        stream.write(TEMPLATE.read_text().replace('__RESULTS__',text))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path)
    parser.add_argument('inputs',nargs='+',type=Path)
    args = parser.parse_args()
    render([json.loads(p.read_text()) for p in args.inputs],args.output)
