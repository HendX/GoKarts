"""Local package and session checks. No signing, uploading or editing baselines."""
import csv
import json
import os
import plistlib
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

root = Path(__file__).resolve().parents[2]
# Apple system Python can inject a different host SDK into subprocesses.
os.environ.pop("SDKROOT", None)
def check(condition, message):
    if not condition:
        raise ValueError(message)

def command(*args):
    return subprocess.check_output(args, cwd=root, text=True)

def plist(path):
    return plistlib.loads(path.read_bytes())

from apple_version import read_project, versions
version, builds = versions(read_project())
prefix = 'Emu Karts '+version
with TemporaryDirectory() as tmp:
    for platform, suffix in [('MACOS',''), ('IOS',' - Unsigned device'), ('IOSSIMULATOR',' - Simulator')]:
        dest = Path(tmp)/platform
        command('ditto','-x','-k',root/'dist'/(prefix+suffix+'.zip'),dest)
        app = dest/'Emu Karts.app'
        check(not any(app.rglob('*.storekit')), 'Local product fixture packaged in '+platform)
        desktop = platform == 'MACOS'
        base = app/'Contents' if desktop else app
        resources = base/'Resources' if desktop else base
        info = plist(base/'Info.plist')
        check(info['CFBundleShortVersionString'] == version, 'Marketing version on ' + platform)
        check(info['CFBundleVersion'] == builds['KartMac' if desktop else 'KartMobile'], 'Build on ' + platform)
        check(not any(k in info for k in ['CFBundleURLTypes','NSLocalNetworkUsageDescription','NSBonjourServices']),platform)
        if not desktop:
            check(set(info['UIDeviceFamily']) == {1,2} and info['MinimumOSVersion']=='17.0',platform)
        binary = (base/'MacOS' if desktop else base)/info['CFBundleExecutable']
        check(any(line.split() == ['platform',platform] for line in command('xcrun','vtool','-show-build',binary).splitlines()), platform)
        if platform != 'IOS':
            command('codesign','--verify','--strict',app)
        for name in ['Scene.metallib' if desktop else 'default.metallib','HireKart.mesh','Surfaces.rgba','Brand/Murals.png' if desktop else 'Murals.png','Paddock/BarrierTyre.mesh']:
            check((resources/name).stat().st_size>0,name)
        check(plist(resources/'PrivacyInfo.xcprivacy') == plist(root/('Tools' if desktop else 'Mobile')/'PrivacyInfo.xcprivacy'),platform)
        print(platform, version, info['CFBundleVersion'], 'local package OK')

evidence = json.loads((root/'Validation/Circuits/coverage.json').read_text())
allowed = {item['game'] for site in evidence['sites'] for item in site['routes'] if item['topology_supported']}
flow = command('bash','Tools/Validation/run.sh','ConsumerReview')
run = command('bash','Tools/Validation/run.sh','MobileReview','0.55')
rows = list(csv.DictReader(run.splitlines()))
# The filmed loop is an offline exception, never count it as a normal route.
study = 'Drift City · Onboard study'
models = json.loads((root/'Validation/Circuits/assessments.json').read_text())['models']
check(models[study]['availability']=='offline study' and study not in allowed, 'Study classification changed')
library = {r['layout'] for r in rows}
# Two simulation directions are explicitly playable offline. Require the
# mapped loop evidence without treating either direction as observed.
custom = {'Oxley · May 2026 · Custom clockwise', 'Bayswater · Custom anticlockwise'}
for name in custom:
    model = models[name]
    observed = model['assessment']['components']['topology']['observed']
    required = {'sequence', 'connections', 'closure'}
    if name.startswith('Bayswater'):
        required.add('branches')
    check(model['availability'] == 'normal' and required <= observed.keys(), name)
check(custom | {study} <= library and library - custom - {study} <= allowed and len(library)==len(rows),
      'Missing evidence or duplicate')
check(sorted(flow.splitlines()) == sorted(r['layout']+' '+mode+(' offline only OK' if r['layout']==study else ' OK') for r in rows for mode in ('Race','Time Trial')), 'Session coverage mismatch')
for row in rows:
    check(row['entrants']=='3' and float(row['one_lap_s'])>0, row)
print(flow,run,sep='')
