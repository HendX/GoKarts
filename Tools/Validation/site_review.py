"""Create a local comparison sheet from a pair of SiteReview captures."""
from pathlib import Path
import sys

folder = Path(sys.argv[1] if len(sys.argv)>1 else 'dist/Site Review')
sections = []
for view,title in [('tower','Control building'),('pit','Pit approach'),('run','Approaching the grid'),('grid','Crossing the grid')]:
    for layout,direction in [('A','clockwise'),('D','anticlockwise')]:
        name = f'{layout}-Track-{view}.png'
        line = f'{title} · {layout} {direction}'
        figures = []
        for build,label in [('Before','0.39.7'),('After','0.39.8')]:
            path = Path(build)/name
            if not (folder/path).is_file(): raise FileNotFoundError(path)
            figures.append(f'<figure><figcaption>{build} · {label}</figcaption><a href="{path}"><img width="1280" height="720" src="{path}" alt="{line}, {build}"></a></figure>')
        sections.append(f'<h2>{line}</h2><div>{"".join(figures)}</div>')
(folder/'index.html').write_text('''<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
<title>Monarto · Grid review</title>
<style>
body{margin:3% auto;width:min(94%,2200px);background:#11161b;color:#eef2f4;font:16px -apple-system,sans-serif}
h1{font-size:clamp(28px,4vw,52px);letter-spacing:-.04em;margin-bottom:0}h2{margin:1.8em 0 .7em}
div{display:grid;gap:1rem;grid-template-columns:1fr 1fr}figure{margin:0}
figcaption{color:#c6d3d8;font-size:.95em;font-weight:bold;margin-bottom:.6rem}
figure+figure figcaption,b{color:#cdf630}img{display:block;width:100%;height:auto}
p{max-width:72ch;line-height:1.5;color:#c6d3d8}
@media(max-width:740px){div{grid-template-columns:1fr}}
</style>
<h1><b>APEX</b> Monarto</h1>
<p>Matched software renders of the grid and pit lane. The cabin is a visual reconstruction from clockwise onboard footage. Its dimensions and access stair are estimates. Select a frame to inspect it at full size.</p>
'''+ '\n'.join(sections)+'\n</html>\n')
