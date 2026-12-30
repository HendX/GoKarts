"""Check a small OSM XML export before treating any way as a driving line.

    python3 Tools/Validation/pooraka_osm.py /path/to/map.osm
    python3 Tools/Validation/pooraka_osm.py --fetch

Reads public map data only. Never edits the game, sends local files, or treats a
pitch perimeter as a lap. Distances are local WGS84 tangent-plane estimates.
"""
import argparse
import json
import math
import urllib.request
import xml.etree.ElementTree as ET

LAT, LON = -34.81395, 138.6325
URL = 'https://api.openstreetmap.org/api/0.6/map?bbox=138.6309,-34.8168,138.6351,-34.8128'
PITCH = '176792037'


def project(node):
    phi = math.radians(LAT)
    e2 = 0.00669437999014
    q = 1 - e2 * math.sin(phi)**2
    n = 6378137 / math.sqrt(q)
    x = math.radians(float(node.get('lon')) - LON) * n * math.cos(phi)
    y = math.radians(float(node.get('lat')) - LAT) * n * (1-e2) / q
    return complex(x, y)


def inspect(source):
    osm = ET.parse(source).getroot()
    if osm.tag != 'osm':
        raise ValueError('Expected OSM XML')
    nodes = {n.get('id'): project(n) for n in osm.findall('node')}
    if not any(abs(p) < 160 for p in nodes.values()):
        raise ValueError('No local nodes near Pooraka. Check the extract bounds.')
    ways = []
    for way in osm.findall('way'):
        tags = {t.get('k'): t.get('v') for t in way.findall('tag')}
        sport = 'karting' in tags.get('sport', '').split(';')
        line = tags.get('highway') == 'raceway' or tags.get('leisure') == 'track'
        if not (sport or line or way.get('id') == PITCH):
            continue
        ids = [n.get('ref') for n in way.findall('nd')]
        missing = sum(i not in nodes for i in ids)
        closed = len(ids) >= 4 and ids[0] == ids[-1]
        area = tags.get('area') == 'yes' or tags.get('leisure') == 'pitch'
        role = 'surface or site' if area else 'line candidate' if line else 'unclassified'
        row = dict(way=way.get('id'), version=way.get('version'), tags=tags, role=role,
                   nodes=len(ids), missing_nodes=missing, closed=closed)
        if len(ids) >= 2 and not missing:
            p = [nodes[i] for i in ids]
            length = sum(abs(a-b) for a, b in zip(p, p[1:]))
            row['way_length_m'] = round(length, 2)
            if closed and line and not area:
                row['difference_from_393_m'] = round(length-393, 2)
        ways.append(row)
    return dict(attribution='© OpenStreetMap contributors, ODbL https://www.openstreetmap.org/copyright',
                pitch_present=any(r['way'] == PITCH for r in ways), ways=ways)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument('file', nargs='?')
    group.add_argument('--fetch', action='store_true', help='Query the public map API once')
    args = parser.parse_args()
    try:
        if args.fetch:
            request = urllib.request.Request(URL, headers={'User-Agent': 'ApexKartLab/0.40.6 (local circuit review)'})
            with urllib.request.urlopen(request, timeout=20) as data:
                result = inspect(data)
        else:
            result = inspect(args.file)
        print(json.dumps(result, ensure_ascii=False, indent=2))
    except (OSError, ET.ParseError, ValueError) as exc:
        parser.error(str(exc))
