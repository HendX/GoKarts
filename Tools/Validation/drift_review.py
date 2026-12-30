"""Plot the simulated Drift City lap. Never infer local geography from speed or elapsed time.
Run after RentalPlans and AdelaideReview --drift --flying-lap. Requires Pillow and ffmpeg.
"""
import csv
import json
import math
import subprocess
import sys
from functools import lru_cache
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

# Use the station parameter of the 3D road, not horizontal distance.
def crossing(road, length):
    def cross(x, y):
        return x[0]*y[1]-x[1]*y[0]
    def diff(p, q):
        return [a-b for a,b in zip(p,q)]
    hits = []
    n = len(road)
    for i,p in enumerate(road):
        u = diff(road[(i+1)%n],p)
        for j in range(i+2,n):
            q = road[j]
            v = diff(road[(j+1)%n],q)
            det = cross(u,v)
            if abs(det) < 1e-7:
                continue
            d = diff(q,p)
            a,b = cross(d,v)/det, cross(d,u)/det
            if 0 <= a < 1 and 0 <= b < 1:
                one = (p[2]+u[2]*a,(i+a)*length/n)
                two = (q[2]+v[2]*b,(j+b)*length/n)
                if abs(one[0]-two[0]) > 1:
                    hits.append(tuple(sorted((one,two))))
    if len(hits) != 1:
        raise ValueError(f"Expected one two-level crossing, found {hits}")
    return hits[0]


def landmarks(plan):
    road, length = plan['road'],plan['length']
    low, high = crossing(road,length)
    step = length/len(road)
    levels = [p[2] for p in road]
    lifted = [i for i,z in enumerate(levels) if z > min(levels)+1e-4]
    flat = [i for i,z in enumerate(levels) if z >= max(levels)-1e-4]
    heights = (step*(min(lifted)-1), step*min(flat), step*max(flat), step*(max(lifted)+1))
    marks = [(0,'Timing line'),(high[1],'Bridge'),(low[1],'Underpass')]
    marks += list(zip(heights,('Climb begins','Upper level','Descent begins','Lower level')))
    for i,s in enumerate(plan['turns'],1):
        j = round(s/step)
        a,b,c = [road[k%len(road)] for k in (j-6,j,j+6)]
        rotation = (b[0]-a[0])*(c[1]-b[1])-(b[1]-a[1])*(c[0]-b[0])
        if abs(rotation)<1e-4:
            raise ValueError(f'Unclear turn {i}')
        marks.append((s,f'T{i} '+('left' if rotation>0 else 'right')))
    return sorted(marks),heights


S = 3
W,H = 448,720
bg,ink,muted,lime,sky,upper = '#0c1118','#f3f6fa','#a5b5c7','#dbfc57','#4fb4db','#c39bf8'

@lru_cache(None)
def font(size,style):
    directory = Path('/System/Library/Fonts')
    return ImageFont.truetype(str(directory/('Menlo.ttc' if style=='mono' else 'Supplemental/Arial '+style+'.ttf')),size*S)

def panel(plan, marks, heights):
    road = plan['road']
    length = plan['length']
    xs,ys,levels = zip(*road)
    ztop = max(levels)
    scale = min(365/(max(xs)-min(xs)),317/(max(ys)-min(ys)))
    def xy(p):
        return (224+(p[0]-(max(xs)+min(xs))*0.5)*scale,290-(p[1]-(max(ys)+min(ys))*0.5)*scale)
    def profile(s,z):
        return (26+396*s/length,593-45*z/ztop)
    def screen(p):
        return tuple(round(c*S) for c in p)
    def stroke(points,color,width):
        draw.line(list(map(screen,points)),fill=color,width=round(width*S),joint='curve')
    def dot(p,r,c):
        x,y = p
        draw.ellipse((screen((x-r,y-r)),screen((x+r,y+r))),fill=c)
    def label(p,s,size,color=ink,style='Bold',anchor='lm'):
        draw.text(screen(p),s,font=font(size,style),fill=color,anchor=anchor)
    def arrow(p,d,size,color):
        theta = math.atan2(d[1],d[0])
        corners = [(p[0]+size*math.cos(theta+a),p[1]+size*math.sin(theta+a)) for a in (0,2.35,-2.35)]
        draw.polygon(list(map(screen,corners)),color)
    base = Image.new('RGB',(W*S,H*S),bg)
    draw = ImageDraw.Draw(base)
    label((24,25),'APEX  /  REJECTED PROTOTYPE',15,lime)
    label((24,63),'Drift City',38,ink,'Bold Italic')
    label((422,62),'ELIZABETH SOUTH',14,muted,anchor='rm')
    label((24,97),'Fictional layout   /   175 m   /   7 model turns',17,muted)
    coords = [xy(p) for p in road]
    def idx(s):
        return round(s*len(road)/length)%len(road)
    def lane(start,end,c):
        pts = coords[start:end+1] if start<end else coords[start:]+coords[:end+1]
        stroke(pts,bg,plan['width']*scale+7)
        stroke(pts,c,plan['width']*scale)
    # The lower straight is drawn before the elevated portion. Expose the
    # underpass on the profile, even when the vehicle is directly below.
    a,b,c,d = map(idx,heights)
    lane(d,a,sky)
    lane(a,b,'#859fde')
    lane(c,d,'#859fde')
    lane(b,c,upper)
    for s in [1,36,48,65,91,109,125,154,172]:
        i = idx(s)
        q,r = coords[i-1],coords[(i+1)%len(coords)]
        arrow(coords[i],(r[0]-q[0],r[1]-q[1]),7,bg)
    x,y = coords[0]
    stroke([(x,y-19),(x,y+19)],ink,3)
    label((x+7,y+32),'GRID',12)
    for j,s in enumerate(plan['turns'],1):
        p = coords[idx(s)]
        dot(p,12,bg)
        label(p,str(j),16,ink,'Bold','mm')
    for x,col,word in [(30,sky,'Floor'),(158,'#859fde','Ramps'),(294,upper,'Upper deck')]:
        dot((x,494),5,col)
        label((x+14,494),word,16)
    stroke([(24,516),(424,516)],'#32404e',1)
    label((24,535),'MODEL HEIGHT',13,muted)
    label((424,535),f'{ztop:.1f} m rise',14,muted,anchor='rm')
    prof = [profile(i*length/len(road),z) for i,z in enumerate(levels)]+[profile(length,0)]
    stroke(prof,'#8193aa',3)
    for s,name in marks:
        if name in ('Bridge','Underpass'):
            x,y=profile(s,levels[idx(s)])
            stroke([(x,y+5),(x,606)],'#536781',1)
            label((x,615),name,13,muted,anchor='mm')
    under = next(s for s,name in marks if name=='Underpass')
    def render(row=None):
        nonlocal draw
        image=base.copy()
        draw=ImageDraw.Draw(image)
        if row is None:
            label((24,654),'Route conflict',24,lime)
            label((24,690),'Recorded lap turns right into the climb',17,muted)
            return image
        s,z=row['station_m'],row['height_m']
        point=xy((row['x_m'],row['y_m']))
        if abs(s-under)<7:
            # Cut away the deck in plan view only while underneath. Keep
            # the deck visible as two dashed edges over the lower route.
            x,y=coords[idx(under)]
            each=plan['width']*scale/2
            stroke([(x-each-5,y),(x+each+5,y)],sky,2*each)
            for edge in (x-each,x+each):
                for k in range(4):
                    yy=y-each+k*each/2
                    stroke([(edge,yy),(edge,yy+each*0.28)],bg,2)
        dot(point,11,bg)
        dot(point,8,lime)
        pos=profile(s,z)
        dot(pos,8,bg)
        dot(pos,5,lime)
        start,crest,down,end=heights
        phase='Climbing' if start<=s<crest else 'Upper deck' if crest<=s<down else 'Descending' if down<=s<end else 'Lower level'
        nearest,name=min(marks,key=lambda m:abs(s-m[0]))
        if abs(nearest-s)<5 and (name[0:1]=='T' or name in ('Bridge','Underpass')):
            phase=name
        if s>length-3:
            phase='Timing line'
        label((24,654),phase,26,lime)
        label((424,654),f"{row['seconds']:05.2f} s",21,ink,'mono','rm')
        label((24,692),f"{s:05.1f} m",17,ink,'mono')
        label((224,692),f"{z:.1f} m high",16,muted,'mono','mm')
        label((424,692),f"{row['speed_kmh']:.0f} km/h",17,ink,'mono','rm')
        return image.resize((W,H),Image.Resampling.LANCZOS)
    return render


def main(src,out):
    plan=json.loads((src/'plan.json').read_text())['Drift']
    marks,heights=landmarks(plan)
    out.mkdir(exist_ok=True,parents=True)
    render=panel(plan,marks,heights)
    render().save(out/'Drift City model.png')
    with (src/'Drift-lap.csv').open() as fh:
        rows=[{k:float(v) for k,v in r.items()} for r in csv.DictReader(fh)]
    for i,r in enumerate(rows):
        if r['frame']!=i or abs(r['seconds']-i/24)>0.00001 or not (src/'Drift-lap'/f'{i:05d}.jpg').is_file():
            raise ValueError(f'Missing or unaligned frame {i}')
    if not rows or rows[0]['station_m']>1 or rows[-1]['station_m']<plan['length']-1:
        raise ValueError('Need one complete flying lap')
    # Chapter times refer to filmed frames, not constant-speed estimates.
    cues = []
    with (out/'Model landmarks.csv').open('w',newline='') as fh:
        writer=csv.writer(fh,lineterminator='\n')
        writer.writerow(['game_landmark','model_station_m','frame','sim_seconds','height_m'])
        for s,name in marks:
            row=min(rows,key=lambda r:abs(r['station_m']-s))
            cues.append((int(row['frame']),name))
            writer.writerow([name,round(s,2),int(row['frame']),round(row['seconds'],3),round(row['height_m'],2)])
    chapters=src/'Drift-chapters.txt'
    with chapters.open('w') as fh:
        print(';FFMETADATA1',file=fh)
        for (start,title),(end,_) in zip(cues,cues[1:]+[(len(rows),'')]):
            if start >= end:
                raise ValueError('Landmarks out of sequence')
            print('[CHAPTER]', 'TIMEBASE=1/24', f'START={start}', f'END={end}', f'title={title}',sep='\n',file=fh)
    cmd=['ffmpeg','-hide_banner','-loglevel','error','-y','-framerate','24','-i',str(src/'Drift-lap'/'%05d.jpg'),
         '-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-framerate','24','-i','pipe:0',
         '-f','ffmetadata','-i',str(chapters),'-map_chapters','2',
         '-filter_complex','[0:v]format=yuv420p[cam];[1:v]format=yuv420p[map];[cam][map]hstack=shortest=1',
         '-frames:v',str(len(rows)),'-an','-c:v','libx264','-crf','17','-preset','fast','-movflags','+faststart',str(out/'Drift City model.mp4')]
    with subprocess.Popen(cmd,stdin=subprocess.PIPE) as enc:
        for row in rows:
            enc.stdin.write(render(row).tobytes())
        enc.stdin.close()
        if enc.wait()!=0:
            raise RuntimeError('ffmpeg failed')


if __name__=='__main__':
    main(*map(Path,sys.argv[1:]))
