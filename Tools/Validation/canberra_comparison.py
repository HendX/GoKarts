"""Offline footage comparison. Source stays on the player's machine."""
import csv
import html
from pathlib import Path

root = Path(__file__).resolve().parents[2]
folder = root / "Validation/Canberra"
def read(build):
    with (folder / f"corners-{build}.csv").open() as f:
        return list(csv.DictReader(f))

cues = [
    "Left around green island", "White column on left", "Right kink at dark rail tip",
    "Black hairpin nose", "Left return beside white wall", "Left at mural",
    "Left tip at mural exit", "Right through the offset", "Left past white post",
    "First right column", "Second right island", "Left beneath mural",
    "Left near shutter wall", "Right beside parked fleet", "Final left into grid", "Stripe",
]
def report():
    old, new = read(92), read(93)
    assert len(old) == len(new) == len(cues)
    rows = []
    for a,b,cue in zip(old,new,cues):
        assert all(a[k] == b[k] for k in ('gate','film_early_s','film_late_s'))
        lo,hi = float(b['film_early_s']),float(b['film_late_s'])
        real = f'{lo:.2f}–{hi:.2f}' if lo != hi else f'{lo:.3f}'
        t = float(b['model_s'])
        lower,upper = float(b['segment_loss_min_s']),float(b['segment_loss_max_s'])
        cls = 'loss' if lower>0 else 'gain' if upper<0 else ''
        rows.append(f"""<tr><th><button data-real="{9.44+(lo+hi)/2:.3f}" data-sim="{t}">{html.escape(b['gate'])}</button></th>
<td>{cue}</td><td>{real}</td><td>{a['model_s']}</td><td>{t:.3f}</td>
<td class="{cls}">{lower:+.2f} to {upper:+.2f}</td><td>{float(b['min_kmh']):.1f}–{float(b['max_kmh']):.1f}</td></tr>""")
    page = """<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Canberra • Flying lap review</title>
<style>
*{box-sizing:border-box}body{margin:auto;max-width:1280px;padding:2vw;background:#0c1216;color:#edf3f6;font:16px system-ui;font-variant-numeric:tabular-nums}
h1{margin:.25em 0;font-style:italic}small{color:#b6ec74;font-weight:700;letter-spacing:.13em}
p{color:#bdcbd1;line-height:1.45;max-width:95ch}
header{position:sticky;top:0;background:#0c1216;padding:8px 0;z-index:1}
section{display:flex;gap:12px}figure{margin:0;flex:1;min-width:0}video{width:100%;aspect-ratio:16/9;max-height:33vh;background:#000}
figcaption{padding:6px 0;font-weight:600}button{font:inherit;border:none;border-radius:5px;background:#273840;color:white;padding:6px 14px;cursor:pointer}
button:hover,button:focus-visible,tr.active button,#play{background:#b6ec74;color:#0c1216}
div{overflow:auto}table{width:100%;border-collapse:collapse;text-align:right;white-space:nowrap}
td,th{padding:7px 10px;border-bottom:1px solid #29383f}td:nth-child(2),th:nth-child(2){text-align:left}
thead{color:#aec4cd;font-size:.86em}tr.active{background:#20362e}.loss{color:#ffc581}.gain{color:#b6ec74}
</style><small>APEX KART LAB &nbsp; / &nbsp; ACT</small><h1>Power Kart Raceway · Canberra</h1>
<p>Pick a gate to compare the two views. Replay starts up to one second before each cue at normal speed. The recordings run independently after the cue. Use the video controls for fine adjustment.</p>
<header><section><figure><video id="real" controls muted playsinline preload="metadata" src="../YTSave.to_YouTube_Media_GArVBENdIOk_Power-Kart-Raceway-27-739_001_1080p.mp4"></video><figcaption>Adult lap · 27.739 s</figcaption></figure>
<figure><video id="sim" controls muted playsinline preload="metadata" src="Canberra%2093.mp4"></video><figcaption>Build 93 · FINAL s</figcaption></figure></section>
<button id="play">Replay cue</button> <button id="pause">Pause both</button> <span id="status" aria-live="polite"></span></header>
<div><table><thead><tr><th>Gate</th><th>Onboard cue</th><th>Film · s</th><th>Build 92 · s</th><th>Build 93 · s</th><th>Interval loss · s</th><th>Sim · km/h</th></tr></thead><tbody>ROWS</tbody></table></div>
<p>Film and build times are cumulative. Interval loss compares the preceding gate to this one using both ends of each film window. Amber means the simulation took longer across the whole bracket. The windows represent visual judgement, not transponder splits. The speed range comes from the simulation only.</p>
<p>If a video is missing, select the original local file. Nothing is uploaded.</p>
<label>Onboard <input type="file" accept="video/*" data-for="real"></label>
<label>Simulation <input type="file" accept="video/*" data-for="sim"></label>
<script>
const byId=id=>document.getElementById(id), players=[byId('real'),byId('sim')];
let current=document.querySelector('tbody button');
function pause(){players.forEach(v=>v.pause())}
function cue(b,run=false){
 pause();current=b;
 document.querySelectorAll('tbody tr').forEach(row=>row.classList.toggle('active',row.contains(b)));
 byId('status').textContent=b.textContent+' · '+b.closest('tr').cells[1].textContent;
 for(const v of players){
  const t=Number(b.dataset[v.id])-(run?1:0);
  v.currentTime=Math.min(t,Number.isFinite(v.duration)?v.duration-0.05:t);
  if(run)v.play().catch(()=>byId('status').textContent='Check local files or use individual playback.');
 }
}
document.querySelectorAll('tbody button').forEach(b=>b.onclick=()=>cue(b));
byId('play').onclick=()=>cue(current,true);byId('pause').onclick=pause;
document.querySelectorAll('input').forEach(i=>i.onchange=()=>{
 if(!i.files.length)return;
 const v=byId(i.dataset.for);if(v.src.startsWith('blob:'))URL.revokeObjectURL(v.src);
 v.src=URL.createObjectURL(i.files[0]);
});
cue(current);
</script></html>"""
    return page.replace('ROWS',''.join(rows)).replace('FINAL',new[-1]['model_s'])

if __name__ == '__main__':
    (root/'dist/Canberra comparison.html').write_text(report())
