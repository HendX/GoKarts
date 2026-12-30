"""Bundle the matched AccessReview views and the two-column SteeringReview video."""
import csv
import shutil
import sys
from pathlib import Path

old, new, evidence, out = map(Path,sys.argv[1:])
out.mkdir(parents=True,exist_ok=True)
parts = ['''<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Apex Kart Lab · Playtest review</title>
<style>
*{box-sizing:border-box}body{margin:auto;background:#101316;color:#eef1f4;font:17px/1.48 system-ui;max-width:1460px;padding:3vw}
h1,h2,h3,p{margin:.5em 0}h1{font-size:clamp(30px,5vw,68px);line-height:1.05;font-style:italic;letter-spacing:-.04em}
h2{margin-top:2.5rem;letter-spacing:-.02em;font-size:30px}p{max-width:88ch;color:#bac5ce}
a,b{color:#d0fa50}nav{display:flex;flex-wrap:wrap;gap:20px;margin:22px 0}button{background:#253139;color:white;font:inherit;padding:7px 16px;border:1px solid #8b959c;cursor:pointer}
button[aria-pressed=true]{color:#132322;background:#d0fa50}video,img,svg{display:block;width:100%;height:auto}
figure{margin:18px 0 30px}figcaption{display:flex;justify-content:space-between;margin:0 0 8px}
.pair{display:grid;grid-template-columns:1fr 1fr;gap:3px}.plan{max-width:840px;margin:auto}
small{font:600 14px system-ui;letter-spacing:.08em;color:#c8d6de}section{border-top:1px solid #45515a;margin:28px 0}
@media(max-width:730px){.pair{grid-template-columns:1fr}body{font-size:15px}}
</style>
<small>APEX KART LAB &nbsp; / &nbsp; FIELD REVIEW &nbsp; / &nbsp; 29 DEC 2026</small>
<h1>From the grid to the coast</h1>
<p>Build 78 comes first in each pair. Build 79 follows with the same camera and lighting.
These are offline frames from the game’s software preview. Select a still to see its original pixels.</p>
<nav><a href="#monartoA">Monarto</a><a href="#park">Nuriootpa</a><a href="#port">Port Elliot</a><a href="#hands">Steering replay</a></nav>''']


def section(key,title,description):
    parts.append(f'<section id="{key}"><h2>{title}</h2><p>{description}</p></section>')
    if key in ['monartoA','park']:
        shutil.copyfile(evidence/(key+'.svg'),out/(key+'.svg'))
        parts.append(f'<a href="{key}.svg"><img class="plan" src="{key}.svg" alt="Location of the previous and new access routes"></a>')


def pair(key,title):
    parts.append(f'<figure><h3>{title}</h3><div class="pair">')
    for folder,ver in [(old,'0.40.1'),(new,'0.40.2')]:
        dest = f'{key}-{ver}.png'
        shutil.copyfile(folder/(key+'.png'),out/dest)
        parts.append(f'<div><figcaption><small>{ver}</small></figcaption><a href="{dest}"><img loading="lazy" src="{dest}" alt="{title} in {ver}"></a></div>')
    parts.append('</div></figure>')


section('monartoA','01 &nbsp; Monarto','The northern merge now meets the same knot as the timed road. The approach angle at this end fell from 34.4° to 0.7° on A clockwise. All four layouts share the access plan. Exact event gate procedures need confirmation.')
for key,title in [('high-in','Approach from the paddock side'),('high-out','Northern join'),('in','Approach at eye height'),('out','Exit at eye height')]:
    pair('monartoA-'+key,title)
section('park','02 &nbsp; Robinson Park','Two separate links replace the loop through the out-grid. The western return is an estimate. In the game, stop in the return bay and hold the brake for 1.25 seconds for a crew transfer. The map shows no driveable shortcut between the grids.')
for key,title in [('high','The two links'),('in','Sweeper approach'),('out','Out-grid')]:
    pair('park-'+key,title)
section('port','03 &nbsp; Port Elliot','The northward sightline reaches a higher ridge 3.43 km away. To the south the small rise behind the yard screens the coastline. Buildings and woodland use modern map data around a historical circuit. Individual roof heights and trees are inferred.')
profiles = list(csv.DictReader((evidence/'port-profile.csv').open()))
for direction,extent,span,minimum in [('S',780,10,-11),('N',4032,225,-12)]:
    rows=[r for r in profiles if r['view']==direction and float(r['distance_m'])<=extent]
    parts.append(f'<h3>{"South" if direction=="S" else "North"} · ground profile</h3><p>Metres relative to the shed. Grey dashes show the old elevation field, excluding decorative hills. Lime shows the new terrain. Blue shows the limiting sightline from the camera.</p>')
    def x(d): return 64+d*988/extent
    def y(z): return 20+216*(span-z)/(span-minimum)
    svg=['<svg viewBox="0 0 1100 288" role="img" aria-label="Elevation relative to the shed"><rect width="1100" height="288" fill="#16212a"/>']
    for z in ([8,4,0,-4,-8] if direction=='S' else [200,150,100,50,0]):
        svg.append(f'<text x="9" y="{y(z)+6}" fill="white">{z}</text><path d="M64 {y(z)}h988" stroke="#354552"/>')
    for d in range(0,extent+1,150 if direction=='S' else 800):
        svg.append(f'<text x="{x(d)}" y="266" fill="white" text-anchor="middle">{d} m</text>')
    eye = float(rows[0]['source_m'])+.96
    peak = max(rows,key=lambda r: float(r['ground_sight_deg']))
    z = eye+(float(peak['mesh_m'])-eye)*extent/float(peak['distance_m'])
    svg.append(f'<path d="M64 {y(eye)}L1052 {y(z)}" stroke="#69bfff" stroke-width="2"/>')
    for key,tint in [('mesh_m','#cbf461'),('previous_clamped_field_m','#b4b6c2')]:
        coords=' '.join('%.1f,%.1f'%(x(float(r['distance_m'])),y(float(r[key]))) for r in rows)
        dash = 'none' if key=='mesh_m' else '9 6'
        svg.append(f'<polyline points="{coords}" stroke-width="3" fill="none" stroke="{tint}" stroke-dasharray="{dash}"/>')
    parts.append(''.join(svg)+'</svg>')
for key in ['south','north','east','west','run-0','run-105','run-205','run-310']:
    pair('port-'+key, key.title() if '-' not in key else 'Driving view · '+key.split('-')[1]+' m')
section('hands','04 &nbsp; Steering under load','Monarto A · two-stroke · Low · 22 m/s at entry. The larger reversal includes a brake application. Both replays have identical recorded vehicle motion. Peak elbow displacement from the initial pose fell from 128 mm to 13 mm.')
parts.append('''<figcaption><small>LEFT &nbsp; 0.40.1</small><small>RIGHT &nbsp; 0.40.2</small></figcaption>
<video loop muted playsinline controls src="Monarto.mp4"></video>
<nav><button data-rate="1" aria-pressed="true">Real time</button><button data-rate="0.25" aria-pressed="false">Quarter speed</button><a href="Monarto.mp4">Open clip</a></nav>
<script>const video=document.querySelector('video');for(const button of document.querySelectorAll('button'))button.onclick=()=>{video.playbackRate=Number(button.dataset.rate);for(const b of document.querySelectorAll('button'))b.setAttribute('aria-pressed',String(b===button));video.play()}</script>
<p>Map data © OpenStreetMap contributors, ODbL 1.0. Derived assets and licence links are in the app's Port Elliot site notice. Heights from S36E138.hgt. No survey or real hardware claim.</p></html>''')
(out/'index.html').write_text('\n'.join(parts))
