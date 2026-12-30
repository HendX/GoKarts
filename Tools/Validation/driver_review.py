"""Assemble an offline, scrub-able before/after comparison from PoseReview."""
import csv
import json
import shutil
import sys
from pathlib import Path

root=Path(sys.argv[1] if len(sys.argv)>1 else 'dist/Fit Review')
metrics={}
rig={}
for folder in ('Before','After'):
    path=root/folder
    rig[folder]=json.loads((path/'bones.json').read_text())
    values = metrics[folder]={}
    with (path/'pose.csv').open() as f:
        for r in csv.DictReader(f):
            kart,n,arm=r['kart'],12+int(r['step']),float(r['side'])
            frame=values.setdefault(kart,{}).setdefault(n,[])
            if arm!=(-1,1)[len(frame)]:
                raise ValueError('Unexpected order of arm samples')
            frame.append([round(float(r[k]),1) for k in ('elbow_deg','upper_out_mm','elbow_drop_mm','wrist_deflection_deg','socket_shift_mm')])
    for kart in ('club','rental','rear','electric'):
        for n in range(25):
            if len(values[kart][n])!=2: raise ValueError('Missing arm')
            for camera in ('quarter','eye','above','side','front','chase'):
                if n%6 and (kart!='club' or camera not in ('quarter','eye')): continue
                frame=path/f'{kart}-{camera}-{n:02d}.png'
                paths=rig[folder][frame.name]
                if list(map(len,paths))!=[4,5,5,5,5]: raise ValueError('Missing landmarks')
                if not frame.is_file(): raise FileNotFoundError(frame)
for movie in ('Steering','Loaded','Kerb'):
    if not (root/(movie+'.mp4')).is_file():
        raise FileNotFoundError('Run steering_review.sh and loaded_review.sh for both driving samples first')
(root/'angles.js').write_text('const angles = '+json.dumps(metrics,allow_nan=False)+'; const rig = '+json.dumps(rig,allow_nan=False)+';\n')
shutil.copyfile(Path(__file__).resolve().parents[1]/'DriverReview.html',root/'index.html')
