"""Build offline, resolution-matched comparisons for MenuReview or MonartoReview.

python3 Tools/Validation/paired_review.py garage before_menu after_menu 'dist/Garage Review'
python3 Tools/Validation/paired_review.py strips before_monarto after_monarto 'dist/Strips Review'
"""
import argparse
from pathlib import Path
from shutil import copyfile
from struct import unpack
from html import escape

def size(image):
    with image.open('rb') as f:
        if f.read(16) != b'\x89PNG\r\n\x1a\n\0\0\0\rIHDR':
            raise ValueError(image)
        return unpack('>II', f.read(8))

def gallery(kind, before, after, root):
    if kind in ('garage', 'results'):
        title = 'Race setup'
        note = 'SwiftUI captures at the indicated backing resolution. Retina uses a 1920 × 1080 layout at 2×. The live Metal layer is excluded.'
        screens = ['tv', 'wide', 'retina', 'qhd', 'hd', 'small']
        names = ['garage-' + key for key in screens]
        labels = ['4K TV', 'Ultrawide', 'Retina', 'QHD', 'Full HD', 'Window']
        if kind == 'results':
            title = 'Race results · P1 Hindmarsh'
            note += ' Three-lap run at the flag and after the field settles. The eight-seat room is a simulated relay fixture.'
            stages = [('flag','At the flag'),('classified','Classified'),('room','Online fixture')]
            names = [prefix + '-' + key for prefix, _ in stages for key in screens]
            labels = [stage + ' · ' + label for _, stage in stages for label in labels]
    elif kind == 'fleet':
        title = 'P1 · Electric kart'
        note = 'Game meshes in the software review renderer. Steering sweeps from left lock to right lock with the same posture, motion and camera on each side.'
        views = ['eye', 'quarter', 'side', 'front', 'above', 'chase']
        steps = [(12, 'Centre'), (6, 'Half left'), (0, 'Left lock'), (18, 'Half right'), (24, 'Right lock')]
        names = [f'electric-{view}-{step:02}' for view in views for step, _ in steps]
        labels = [f'{view.title()} · {label}' for view in views for _, label in steps]
    else:
        title = 'Monarto · Track edges'
        note = 'Fixed driver camera and rig. Compare the former automatic kerbs with footage-based strip placement. Locations and extents are approximate.'
        names = sorted(p.stem for p in before.glob('monarto*.png'))
        if len(names) != 24 or names != sorted(p.stem for p in after.glob('monarto*.png')):
            raise ValueError('Expected matching sets of 24 Monarto views')
        labels = []
        for name in names:
            route, direction, landmark = name.split('-', 2)
            labels.append(f'{route[-1]} · {direction.upper()} · {landmark.replace("-", " ")}')
    options = []
    for stem, label in zip(names, labels):
        name = stem + '.png'
        w, h = size(before / name)
        if size(after / name) != (w, h):
            raise ValueError(f'Mismatched resolution for {name}')
        for source, folder in ((before,'Before'), (after,'After')):
            target = root / folder / name
            if target.resolve() != (source / name).resolve():
                target.parent.mkdir(parents=True, exist_ok=True)
                copyfile(source / name, target)
        options.append(f'<option value="{escape(name)}">{escape(label)}　{w} × {h}</option>')
    (root / 'index.html').write_text(PAGE.replace('{title}', title).replace('{note}', note)
                                    .replace('{options}', '\n'.join(options)))

PAGE = """<!doctype html><html lang="en"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Apex Kart Lab · {title}</title>
<style>
*{box-sizing:border-box}body{margin:3vw;background:#101317;color:#eee;font:16px system-ui}
header,nav,main{display:flex;gap:1vw;align-items:center;flex-wrap:wrap}header{justify-content:space-between}
h1{font-size:clamp(23px,3vw,36px);letter-spacing:-.04em;margin:.15em 0}
small{font-weight:750;color:#9ae5d8;letter-spacing:.15em}
select,button{font:inherit;max-width:100%;padding:.62em;color:#fff;border:1px solid #647585;background:#202a33;cursor:pointer}
:focus-visible{outline:3px solid #9ae5d8}p{color:#bdc8d0;line-height:1.45}
main{align-items:flex-start}a{flex:1 1 440px;color:inherit;text-decoration:none}
img{display:block;width:100%;margin:.6em 0}strong{color:#9ae5d8}main.large{display:block}
</style>
<header><div><small>APEX KART LAB</small><h1>{title}</h1></div><nav>
<select aria-label="Camera or screen">{options}</select>
<button aria-label="Previous">←</button><button aria-label="Next">→</button>
<button aria-pressed="false">Stack views</button></nav></header>
<p>{note} Select either image for native pixels.</p>
<main><a>Before<img alt="Before"></a><a><strong>After</strong><img alt="After"></a></main>
<script>
const pick = document.querySelector('select'), [prev,next,stack] = document.querySelectorAll('button')
function show(){
  for (const el of document.images){
    el.src = el.parentNode.href = el.alt + '/' + pick.value
    el.parentNode.target = '_blank'
  }
}
function move(n){pick.selectedIndex=(pick.selectedIndex+pick.length+n)%pick.length;show()}
prev.onclick=()=>move(-1)
next.onclick=()=>move(1)
stack.onclick=()=>stack.setAttribute('aria-pressed', document.querySelector('main').classList.toggle('large'))
pick.onchange=show
document.onkeydown=e=>{
  if(e.target===pick||e.metaKey||e.altKey||e.ctrlKey)return
  if(e.key==='ArrowRight')move(1)
  if(e.key==='ArrowLeft')move(-1)
}
show()
</script></html>"""

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('kind', choices=['garage', 'strips', 'results', 'fleet'])
    for arg in ('before','after','root'):
        parser.add_argument(arg, type=Path)
    gallery(**vars(parser.parse_args()))
