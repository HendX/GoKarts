"""Check reuse of a master trace in metres. No claim about surveyed accuracy."""
import csv
import math
import sys
from pathlib import Path

here = Path(__file__).resolve().parents[2] / 'Validation' / 'Reach'
root = Path(sys.argv[1]) if len(sys.argv)>1 else here
master = {'Monarto': ('A-Track', 'B-Track', 'C-Track', 'D-Track'),
          'The Bend': ('Grand-Prix', 'Sprint', 'Challenge')}
expected = {(key, rev) for name, keys in master.items() for key in keys
            for rev in (('false', 'true') if name == 'Monarto' else ('false',))}

def read(path):
    with path.open() as f:
        data = list(csv.DictReader(f))
    table = {(row['layout'], row['reverse']):row for row in data}
    if len(table)!=len(data) or set(table)!=expected:
        raise ValueError(f'Unexpected layouts in {path}')
    for row in data:
        for key in ('metres_per_plan_unit','pit_length_m','local_vertices'):
            if not 0<float(row[key])<math.inf:
                raise ValueError(f'Invalid {key} in {path}')
        if row['reverse']=='true':
            forward = table[row['layout'],'false']
            if any(row[k]!=forward[k] for k in row if k!='reverse'):
                raise ValueError(f'Inconsistent reverse site at {row["layout"]}')
    return table

before,after = (read(root/f'site-{version}.csv') for version in ('before','after'))
with (root/'site-fit.csv').open('w') as f:
    out = csv.writer(f,lineterminator='\n')
    out.writerow(['venue','route','base','scale_ratio','shift_at_100m_m','pit_path_m',
                  'pit_delta_m','old_post_margin_m','vertex_delta'])
    for venue, keys in master.items():
        base = after[keys[0],'false']
        for key in keys:
            old,new = before[key,'false'],after[key,'false']
            if any(new[k]!=old[k] for k in old if k!='local_vertices'):
                raise ValueError(f'Layout change at {key} requires an explicit geometry review')
            ratio = float(new['metres_per_plan_unit'])/float(base['metres_per_plan_unit'])
            pit,ref = float(new['pit_length_m']),float(base['pit_length_m'])
            if not math.isclose(pit, ratio*ref,abs_tol=0.001):
                raise ValueError(f'Unexplained pit-path residual at {key}')
            # Signed distance to the nearest edge from the most exposed
            # of the former three rear post centres, excluding post radius.
            margin = new['former_post_m']
            out.writerow([venue,key,keys[0],f'{ratio:.6f}',f'{(ratio-1)*100:+.3f}',
                          f'{pit:.3f}',f'{pit-ref:+.3f}',f'{float(margin):.3f}' if margin else '',
                          int(new['local_vertices'])-int(old['local_vertices'])])
