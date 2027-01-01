"""Reconcile national evidence with a CircuitReview export and write the index."""
import csv
import datetime
import json
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[2]
folder = root / 'Validation/Circuits'
registry = json.loads((folder / 'australia.json').read_text())
venues = registry['venues']
assessments = json.loads((folder/'assessments.json').read_text())['models']
catalogue = [item for v in venues for item in v['layouts'] if item['game']]
normal = [item for item in catalogue if item['availability']=='normal']
sites = sum(any(item['availability']=='normal' for item in v['layouts']) for v in venues)
# Count source-scoped layout observations separately from discovery listings.
researched = sum(any(o.get('layout') for o in v.get('observations',[])) for v in venues)
modelled = sum(any(r['game'] for r in v['layouts']) for v in venues)
selectable = sum(any(r['availability'] in ('normal','offline study') for r in v['layouts']) for v in venues)
verified = [r for r in catalogue if r['reconstruction']=='verified']
verified_sites = sum(any(r in verified for r in v['layouts']) for v in venues)
summary = ("**Development inventory.** Normal and playable below describe the research build. "
           "The narrower [consumer roster and validation gates](Validation/Release/README.md) govern distribution.\n\n"
           f"{len(venues)} discovered sites across eight jurisdictions. {researched} have a source observation linked to a named layout. "
           f"{modelled} have game models, {selectable} are accessible offline and {verified_sites} are verified.\n\n"
           f"{sum(len(v['layouts']) for v in venues)} registered layouts include {len(catalogue)} game models. "
           f"{sites} sites have {len(normal)} provisional estimates. "
           f"{sum(x['availability']=='offline study' for x in catalogue)} offline study, "
           f"{sum(x['availability']=='lab only' for x in catalogue)} lab-only studies and {len(verified)} verified layouts. "
           "Reverse drives are excluded. [Audit and coverage](CIRCUIT_AUDIT.md).")
routes = list(csv.DictReader(Path(sys.argv[1] if len(sys.argv)>1 else folder/'routes-After.csv').open()))
game = {r['name']:r for r in routes if r['reverse']=='false'}
variants = {(r['name'],r['reverse']) for r in routes}

def check(ok, message):
    if not ok:
        raise ValueError(message)

check(len(variants)==len(routes), 'Duplicate route')
for r in routes:
    m = float(r['target_m'])
    check(abs(float(r['chord_sum_m'])/m-1)<.01 and .9<float(r['max_step_ratio'])<1.1
          and 0<float(r['closure_step_m'])<2.1 and float(r['planned_s'])>0, r['name'])
check(len(venues)==len(set(v['id'] for v in venues)), 'Duplicate venue')
check(set(v['state'] for v in venues)==set('SA VIC NSW QLD ACT TAS NT WA'.split()), 'Missing jurisdiction')
# Maturity describes release readiness. An estimate may have no independent
# accuracy measurements. Never promote one by counting its sources.
def maturity(v, route):
    if not route:
        return 'research required' if v.get('request') else 'registered'
    if route['availability'] != 'normal':
        return 'research required'
    return {'provisional':'provisional', 'substantially verified':'developing',
            'verified':'verified'}[route['reconstruction']]

def topology(route,owner):
    if not route or not route.get('game') or route['availability'] != 'normal':
        return False
    observed = assessments[route['game']]['assessment']['components']['topology']['observed']
    needed = {'sequence','connections','closure','direction'}
    if route.get('model_segments') or sum(t['game'] is not None for t in owner['layouts'])>1:
        needed.add('branches')
    if 'multi-level' in owner['type']:
        needed.add('crossings')
    return needed <= observed.keys()

def national_record(v):
    routes = []
    for item in v['layouts'] or [None]:
        game_id = item and item['game']
        review = assessments.get(game_id,{}).get('assessment',{})
        routes.append(dict(layout=item and item['name'],game=game_id,
                           maturity=maturity(v,item),topology_supported=topology(item,v),
                           playable=bool(item and item['availability']=='normal'),
                           accuracy_pct=review.get('accuracy_pct'),tested_pct=review.get('tested_pct'),
                           coverage_pct=review.get('coverage_pct'),confidence=review.get('confidence_floor')))
    return dict(id=v['id'],state=v['state'],category=v['type'],routes=routes,
                researched=any(o.get('layout') for o in v.get('observations',[])) or
                           any((t['coverage_pct'] or 0)>0 for t in routes),
                blocked=bool(v.get('request') and not any(t['playable'] for t in routes)))

def counts(group):
    routes = [t for v in group for t in v['routes']]
    return dict(identified=len(group),researched=sum(v['researched'] for v in group),
                topology_sites=sum(any(t['topology_supported'] for t in v['routes']) for v in group),
                playable_sites=sum(any(t['playable'] for t in v['routes']) for v in group),
                playable_layouts=sum(t['playable'] for t in routes),
                **{stage.replace(' ','_'):sum(t['maturity']==stage for t in routes)
                   for stage in ('provisional','developing','verified','high fidelity')},
                blocked_sites=sum(v['blocked'] for v in group))

index = [national_record(v) for v in venues]
for v in index:
    for t in v['routes']:
        check(not t['playable'] or v['researched'], 'Playable route without research '+v['id'])
        check(t['playable'] or t['maturity'] in ('registered','research required'), 'Unreleased maturity')
        check(not t['topology_supported'] or t['playable'], 'Ineligible topology')
        check(t['accuracy_pct'] is None or t['tested_pct']>0, 'Unsupported accuracy')
totals = counts(index)
check(totals['playable_layouts']==len(normal) and totals['playable_sites']==sites,'Release mismatch')
def groups(key):
    return {k:counts([v for v in index if v[key]==k]) for k in sorted({v[key] for v in index})}
coverage = dict(total=totals,state=groups('state'),category=groups('category'),sites=index)
(folder/'coverage.json').write_text(json.dumps(coverage,indent=2,ensure_ascii=False)+'\n')
def matrix(key):
    def row(label,stats):
        return '|'+label+'|'+'|'.join(map(str,stats.values()))+'|'
    return '\n'.join(['|'+key.title()+'|Known|Researched|Topology|Playable sites|Layouts|Provisional|Developing|Verified|High fidelity|Blocked|',
                      '|---|'+'---:|'*len(totals),
                      *[row(k,v) for k,v in coverage[key].items()],row('Australia',totals)])
summary += """

### National maturity

[Machine breakdown](Validation/Circuits/coverage.json). Researched includes sites with a named layout observation or a credited component in the geometry audit. This includes direct model evidence missed by the observation-only count above. Topology counts sites with at least one released route supported for ordered sequence, connections, closure and direction. This is an evidence threshold, not verification. Some legacy playable estimates still lack direction evidence. Layouts and maturity counts cover normal releases only. Blocked counts non-playable sites with a specific open request. Other discovery leads remain in the research queue. Category uses the register's venue classification so a mixed site appears once. Null routes are placeholders for undiscovered layouts.

""" + matrix('state') + '\n\n' + matrix('category')

intro = """# Australian karting circuit registry

[Machine-readable register](Validation/Circuits/australia.json) · [Accuracy, rights and review procedure](CIRCUIT_ACCURACY.md)

Discovery set checked through 30 December 2026. Coverage is incomplete. Listed means the venue has an operator, club or event listing. Verify opening and layout eligibility before relying on it. Closed-unspecified leaves the duration unresolved. A dash or JSON null means unknown. Coordinates are reference anchors in latitude, longitude order. No imagery is embedded. The linked records support venue and distance claims. Route labels can be game names or descriptive shorthand.

Priority 1 includes blocked and modelled sites. Priority 2 covers promising additions with shared routes, unusual terrain, indoor transitions or geographic value. Priority 3 requires more primary evidence. A published length alone does not establish a route. The Tasmanian entries use the indexed club list because its direct address redirected to the national page. Canberra relief relies on an indexed club page. CW and ACW denote clockwise and anticlockwise.

|State|Site and sources|Use|Status|Reference lengths in metres|Work|
|---|---|---|---|---|---|"""
rows, audit, mapped, observations = [], [], set(), []
for v in sorted(venues,key=lambda x:(x['state'],x['venue'])):
    name = v['venue']
    datetime.date.fromisoformat(v['checked'])
    check(v['status'] in ('listed','active','temporarily closed','permanently closed','historical','proposed','closed-unspecified'),name)
    check(v['sources'] and all(s.startswith('https://') or (s.startswith('Validation/') and (root/s.split('#',1)[0]).resolve().is_relative_to(root/'Validation') and (root/s.split('#',1)[0]).is_file()) for s in v['sources']),name)
    if v['anchor']:
        lat,lon=v['anchor']
        check(-45<lat<-10 and 110<lon<155, name)
    refs=' '.join(f'[ref {i}]({s})' for i,s in enumerate(v['sources'],1))
    options = [item['name'] for item in v['layouts']]
    check(len(options)==len(set(options)), 'Ambiguous layout '+name)
    recorded = set()
    for item in v.get('observations',[]):
        layout = item['layout']
        length = item['length_m']
        check(layout is None or layout in options, 'Observation has no matching route at '+name)
        check(item['source'] in v['sources'] and item['scope'], 'Missing provenance '+name)
        check(item['direction'] in (None,'CW','ACW','CW / ACW') and (length is None or length>0), name)
        key = (layout,item['scope'],item['source'])
        check(key not in recorded,'Duplicate evidence '+name)
        recorded.add(key)
        observations.append(f"|{name}|{layout or '—'}|[{item['scope']}]({item['source']})|{item['direction'] or '—'}|{length or '—'}|")
    descriptions=[]
    paths=set()
    for route in v['layouts']:
        ref=route['reference_m']
        label=route['game']
        check(ref is None or ref>0,name)
        descriptions.append(f"{route['name']} {ref or '—'} {route['direction'] or ''}".strip())
        if not label: continue
        check(label in game and label not in mapped, str(label))
        mapped.add(label)
        r=game[label]
        if v['id']=='barossa':
            check((label,'true') not in variants and (float(r['min_width_m']),float(r['max_width_m']))==(7,8),label)
        elif v['id'] in ('bayswater','oz-thomastown','hyper-sydney','power-kart','oz-ekarts','hyperdrive','gameover-oxley','pp-malaga','pp-joondalup','pp-bibra-lake','pp-braybrook','pp-campbellfield','pp-moorabbin'):
            check((label,'true') not in variants and r['pit_path_samples']=='0',label)
        elif route['availability']=='offline study':
            check((label,'true') not in variants and r['pit_path_samples']=='0',label)
        else:
            check((label,'true') in variants,label)
        if route.get('reference_turns') is not None:
            check(int(r['turns']) == route['reference_turns'], 'Published turn count mismatch '+label)
        if 'model_segments' in route:
            chain=tuple(route['model_segments'])
            check(len(chain)==int(r['turns']) and chain not in paths,'Invalid route sequence '+label)
            paths.add(chain)
            check(int(r['pit_path_samples'])>1,'Missing pit path '+label)
        if v['width_m'] is not None:
            check(abs(float(r['min_width_m'])-v['width_m'])<0.01,label+' minimum width')
            check(abs(float(r['max_width_m'])-(v['straight_width_m'] or v['width_m']))<0.01,label+' maximum width')
        m=float(r['target_m'])
        delta=f'{m-ref:+g}' if ref and m!=ref else '0' if ref else '—'
        decision=assessments[label]
        check(decision['availability']==route['availability'] and decision['status']==route['reconstruction'],label)
        audit.append(f"|{label}|{decision['availability']} · {decision['status']}|{ref or '—'}|{m:g}|{delta}|{float(r['chord_sum_m']):.2f}|{r['turns']}|{r['pit_path_samples']}|")
    check(any(r['game'] for r in v['layouts'])==(v['implementation']=='modelled'),name)
    disposition=', '.join(sorted({r['availability'] for r in v['layouts']})) or 'research'
    rows.append(f"|{v['state']}|{name}, {v['locality']} {refs}|{v['type']}|{v['status']}|{', '.join(descriptions) or '—'}|{v['priority']} · {disposition}|")
details = """## Model inventory and release status

Δ compares nominal game length with the selected reference (Pooraka uses a mapped lap, Drift City an approximate operator length). Pooraka now uses a [local aerial fit](Validation/Pooraka/README.md) with unverified scale and direction. Drift City is available as a labelled offline onboard study. Kartmania, OZ EKARTS, Southern, X Karts and Mallala require the developer lab. A matching distance does not establish the shape. Chords measure the actual sampled centreline in plan, including the closing edge. A small difference is expected from sampling a curved path. Pit samples count points in the model. They convey no independent accuracy information.

|Layout|Scope|Reference m|Game m|Δ m|Chords m|Model turns|Pit samples|
|---|---|---:|---:|---:|---:|---:|---:|"""
evidence = """## Configuration evidence

These observations keep conflicting figures and event directions separate. A missing layout means the cited document could not be tied confidently to an individual route. A meeting establishes a scheduled direction for that event only. Capacity refers to the cited site or meeting.

|Venue|Layout|Scope and source|Direction|Length m|
|---|---|---|---|---:|"""
text='\n'.join([intro.replace('Discovery set checked',summary+'\n\nDiscovery set checked'),*rows,'',details,*audit,'',evidence,*observations,'','## Research and development queue',''])
text+='\n'+'\n'.join(f"* **{v['venue']}** · {v['next']}" for v in sorted(venues,key=lambda x:x['priority']))+'\n'
(root/'AUSTRALIAN_CIRCUIT_REGISTRY.md').write_text(text)
print(len(venues),'sites,',len(mapped),'base models,',len(normal),'normal estimates,',len(routes),'directional model checks')
