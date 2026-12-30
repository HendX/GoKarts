"""Offline district scenery. Keep the ODbL extract separate from the height field."""
import argparse
import json
import math
from pathlib import Path
import random
import re
import xml.etree.ElementTree as ET
import BakePortElliot as near


def vegetation(areas):
    """Approximate canopy within mapped stands. Keep water and development clear."""
    def contains(x,y,ring):
        crossings = 0
        for (x0,y0),(x1,y1) in zip(ring,ring[1:]):
            if (y0>y) != (y1>y) and x < x0+(x1-x0)*(y-y0)/(y1-y0):
                crossings += 1
        return crossings%2

    def overlap(x,y,pad,box):
        l,r,b,t = box
        return l-pad < x < r+pad and b-pad < y < t+pad

    blocks = [(box,ring) for _,kind,box,ring in areas if kind not in ('wood','forest','scrub')]
    for key,kind,box,ring in areas:
        if kind not in ('wood','forest','scrub'):
            continue
        rng = random.Random(key)
        l,r,b,t = box
        for x0 in range(int(max(l,-980)), int(min(r,980)), 9):
            for y0 in range(int(max(b,-980)), int(min(t,980)), 9):
                x,y = round(x0+9*rng.random(),2), round(y0+9*rng.random(),2)
                d = math.hypot(x,y)
                if d < 135 or d > 980 or not contains(x,y,ring):
                    continue
                if rng.random() > min(1,300/d):
                    continue
                if any(overlap(x,y,0,bb) and contains(x,y,poly) for bb,poly in blocks):
                    continue
                yield [x,y,round(rng.uniform(1,3) if kind == 'scrub' else rng.uniform(5,12),2)]


def bake(osm, hgt, output):
    source = (near.ROOT/'Sources/RacingCore/PortElliotSurveyData.swift').read_text()
    lat, lon = map(float, re.search(r'wall at ([-.\d]+), ([.\d]+)\.',source).groups())
    buildings = {int(w) for w in re.findall(r'Building\(id:(\d+)',source)} | {near.SHED}
    roads = {int(w) for w in re.findall(r'Road\(id:(\d+)',source)}
    doc = ET.parse(osm).getroot()
    coords = {p.get('id'): (round((float(p.get('lon'))-lon)*near.MX,2),
                            round((float(p.get('lat'))-lat)*near.MY,2)) for p in doc.findall('node')}
    result = dict(source='© OpenStreetMap contributors, ODbL 1.0', origin=[lat,lon],
                  buildings=[], streets=[], coast=[])
    areas = []
    for w in doc.findall('way'):
        key = int(w.get('id'))
        tags = {t.get('k'):t.get('v') for t in w.findall('tag')}
        ps = [coords[n.get('ref')] for n in w.findall('nd')]
        cover = tags.get('natural',tags.get('landuse'))
        zone = 'built' if 'building' in tags else cover
        if zone in ('built','water','forest','wood','scrub','farmland','industrial','commercial') and len(ps)>3 and ps[0]==ps[-1]:
            x,y = zip(*ps)
            bounds = (min(x),max(x),min(y),max(y))
            if max(x)>-990 and min(x)<990 and max(y)>-990 and min(y)<990:
                areas.append((key,zone,bounds,ps))
        if tags.get('natural') == 'coastline':
            result['coast'].extend(near.clip_road(ps,2304))
        if tags.get('building') and key not in buildings and ps[0] == ps[-1]:
            ring = [p for p,q in zip(ps,ps[1:]) if p != q]
            if len(ring) < 3 or max(map(lambda p:math.hypot(*p),ring)) > 1250:
                continue
            levels = tags.get('building:levels','')
            result['buildings'].append(dict(id=key, outline=ring, faces=near.roof_triangles(ring),
                levels=int(levels) if levels.isdecimal() else None, kind=tags['building'],
                shape=tags.get('roof:shape')))
        road = tags.get('highway','')
        width = {'primary':8,'secondary':7,'residential':6,'tertiary':6,'service':4,'unclassified':5}.get(road)
        if width:
            for run in near.clip_road(ps,1250):
                for a,b in zip(run,run[1:]):
                    # Trim already modelled runs to the exact near export boundary.
                    parts = [(a,b)]
                    if key in roads:
                        for clipped in near.clip_road([a,b]):
                            parts = [(a,clipped[0]),(clipped[-1],b)]
                    for p,q in parts:
                        if math.dist(p,q) > 0.05:
                            result['streets'].append(dict(id=key,a=p,b=q,width=width))
    result['canopy'] = list(vegetation(areas))
    print('Canopy',len(result['canopy']))
    print('Buildings',len(result['buildings']),'with levels',sum(bool(b['levels']) for b in result['buildings']),
          'road segments',len(result['streets']))
    (output/'PortDistrict.json').write_text(json.dumps(result,separators=(',',':'))+'\n')
    near.GRID_SIDE, near.GRID_STEP = 193, 24
    heights = [int(d) for line in near.terrain(hgt,lat,lon) for d in line.strip().strip(',').split(',')]
    centre = [heights[j*193+i] for j in range(80,113) for i in range(80,113)]
    if centre != list(map(int,re.findall('-?\\d+',source.split('[Int16] = [')[1].split(']')[0]))):
        raise ValueError("HGT tile does not match the existing track area")
    # The view north continues up the slope beyond the edge of the inner
    # grid. Sample that strip alone at half density. Reuse its boundary.
    near.GRID_SIDE, near.GRID_STEP = 97, 48
    strip = near.terrain(hgt,lat+2304/near.MY,lon)
    north = [int(d) for line in strip[48:] for d in line.strip().strip(',').split(',')]
    if north[:97] != heights[-193::2]:
        raise ValueError('Terrain does not meet on northern boundary')
    field = dict(side=193,spacing=24,dm=heights,north=north)
    (output/'PortHeight.json').write_text(json.dumps(field,separators=(',',':'))+'\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('map',type=Path)
    parser.add_argument('tile',type=Path)
    parser.add_argument('destination',type=Path)
    args = parser.parse_args()
    bake(args.map,args.tile,args.destination)
