"""Check the simulator export. Output is a fraction of the wheel range."""
import csv, math, sys
from collections import defaultdict

groups = defaultdict(list)
with open(sys.argv[1]) as f:
    for row in csv.DictReader(f):
        key = row['event'], row['contacts'], int(float(row['lockDeg']))
        for field in list(row)[2:-3]:
            assert math.isfinite(float(row[field])), (key,field)
        assert abs(float(row['output'])) <= .4
        if abs(float(row['output'])) >= 0.001:
            assert float(row['output'])*float(row['filteredNm']) > 0, (key,row['time'])
        groups[key].append(row)

writer = csv.writer(sys.stdout,lineterminator='\n')
writer.writerow('event contacts lockDeg samples rawPeakNm filteredPeakNm columnRMSPercent classicRMSPercent compression slew guard'.split())
for key, frames in groups.items():
    def values(field):
        return [float(row[field]) for row in frames]
    def peak(field):
        return round(max(map(abs,values(field))),3)
    def rms(field):
        return round(100*math.sqrt(sum(x*x for x in values(field))/len(frames)),3)
    assert all(abs(t-(i+1)/120)<.00001 for i,t in enumerate(values('time')))
    assert (peak('output') == 0) == (key[0]=='stationary'), key
    if key[0]=='slalom':
        assert min(values('output'))<-.02 and max(values('output'))>.02
    if key[0]=='understeer' and key[1]=='false':
        assert values('trailL')[1200] < values('trailL')[960]*0.5
        assert abs(values('output')[1200]) < abs(values('output')[960])
    counts = [sum(r[f]=='true' for r in frames) for f in ('compressed','slew','guarded')]
    assert counts[-1]==0, key
    writer.writerow([*key,len(frames),peak('rawNm'),peak('filteredNm'),rms('output'),rms('classic'),*counts])
assert len(groups)==32
