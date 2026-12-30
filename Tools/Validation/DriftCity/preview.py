"""Local-only comparison movie. Never include source footage in the game or audit."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess

from render import draw, line, project, text, FLOOR, DECK, RAMP, WHITE, INK, MUTED, PANEL

ROOT = Path(__file__).resolve().parents[3]
MAP = (1746,465,19)


def frame(header, p, index):
    t = index/60
    i,r = divmod(index,9)
    def mix(q):
        return q[i]+(q[i+1]-q[i])*r/9
    s = mix(p['station'])
    x,y = project([[mix(axis) for axis in zip(*p['aligned'])]],MAP)[0]
    color = FLOOR if s<16 or s>=80 else DECK if 26<=s<70 else RAMP
    sections = [(0,'Chequered stripe'), (7,'Right at the shutters'), (16,'Wall-side climb'),
                (26,'Right at the windows'), (37,'Upper straight'), (53,'Upper right arc'),
                (70,'Descent'), (80,'Left beneath the deck'), (92,'Return to the stripe')]
    label = next(label for lower,label in reversed(sections) if s>=lower)
    trail = project(p['aligned'][max(i-8,0):i+1], MAP)+[(x,y)]
    return ''.join([header, line(trail,WHITE,4),
        f'<circle cx="{x}" cy="{y}" r="16" fill="{INK}" stroke="#ffffff" stroke-width="3"/>',
        f'<circle cx="{x}" cy="{y}" r="10" fill="#ff705a"/>',
        text(1344,209,label,31,color,True),
        text(1856,164,f'00:{t+18.8:05.2f}',22,WHITE,True,0,'end'),
        line([(32,854),(32+1280*index/1232,854)],FLOOR,5),
        '</g></svg>'])


def preview(movie,output):
    data = json.loads((ROOT/'Validation/Rentals/drift-fit.json').read_text())
    ref = json.loads((ROOT/'Validation/Circuits/evidence.json').read_text())['sources'][data['source']]
    h=hashlib.sha256()
    with movie.open('rb') as f:
        for chunk in iter(lambda:f.read(1024*1024),b''):
            h.update(chunk)
    if h.hexdigest()!=ref['sha256']:
        raise ValueError('Video clock needs the original encode')
    p = data['passes'][0]
    a,b = p['stripe_frames']
    if (p['start_s']*60+a,b-a)!=(1128,1233):
        raise ValueError('This comparison covers the first fitted interval only')
    header = ''.join(['<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="884">',
        f'<rect width="1920" height="884" fill="{INK}"/>',
        '<g font-family="Helvetica Neue, Helvetica, sans-serif" stroke-linejoin="round" stroke-linecap="round">',
        text(32,69,'Drift City',42,WHITE,True),text(265,68,'Elizabeth South, SA',25,MUTED),
        text(1887,64,'ONBOARD   /   ESTIMATED CAMERA PATH',20,FLOOR,True,2,'end'),
        f'<rect x="1312" y="112" width="576" height="720" fill="{PANEL}"/>',
        text(1344,164,'SOURCE TIME',17,MUTED,True,1.7),
        draw(data['estimate'],MAP),
        line([(1346,732),(1371,732)],FLOOR,7),text(1386,739,'Floor',21,WHITE,True),
        line([(1490,732),(1515,732)],DECK,7),text(1529,739,'Upper deck',21,WHITE,True),
        line([(1700,732),(1725,732)],RAMP,6,'stroke-dasharray="3 8"'),text(1741,739,'Ramps',21,WHITE,True),
        text(1344,784,'Relative scale   /   Approximate transitions',21,MUTED),
        text(1344,861,'Full Send Racing   ·   qA35SE1ghsw   ·   Private review',17,MUTED)])
    output.parent.mkdir(parents=True,exist_ok=True)
    cmd = ['ffmpeg','-nostdin','-loglevel','error','-n','-f','image2pipe','-framerate','60',
           '-vcodec','png','-i','pipe:0','-ss','18.8','-t','20.55','-i',str(movie.resolve()),
           '-filter_complex','[1:v]scale=1280:720:flags=lanczos[video];[0:v][video]overlay=32:112:shortest=1[out]',
           '-map','[out]','-an','-c:v','libx264','-preset','veryfast','-crf','17','-pix_fmt','yuv420p',
           '-movflags','+faststart',str(output)]
    with subprocess.Popen(cmd,stdin=subprocess.PIPE) as writer:
        for i in range(b-a):
            png = subprocess.run(['rsvg-convert'],input=frame(header,p,i).encode(),
                                 stdout=subprocess.PIPE,check=True).stdout
            writer.stdin.write(png)
        writer.stdin.close()
        if writer.wait():
            raise RuntimeError('Could not render the comparison')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('movie',type=Path)
    parser.add_argument('output',type=Path)
    args=parser.parse_args()
    preview(args.movie,args.output)
