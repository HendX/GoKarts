"""Build the offline comparison from two indoor, outdoor and wet capture sets.

Pass the destination, then the three before directories, then the three
after directories. The wet captures need ContactView output at DIR.csv.
"""
import argparse
import json
from pathlib import Path
from shutil import copyfile

HALL = [
    ('P155', 'Double left', '55 m. Look along the inside stacks at floor level, then across to the protective rails.'),
    ('P1215', 'Return', '215 m. Follow the two courses of tyres as the barrier turns away.'),
    ('P112', 'First left', '12 m. Check the rubber shoulders and the gaps between neighbouring stacks.'),
    ('P1112', 'Infield', '112 m. Look across the parallel lanes to the far barriers.'),
    ('P1167', 'Back straight', '167 m. Check the stack silhouettes against the workshop and shutter bays.'),
    ('P1-10', 'Grid', '10 m before the line. Compare the distant stacks and check the approach to the gantry.'),
]
PARK = [
    ('Trackside', 'Main straight', 'Look along the road on the left and through the breaks in the canopy beyond the grid.'),
    ('Nuriootpa', 'Turn two', 'Check the gap between the arrows and the number, and the trees around the marshal post.'),
    ('Rain', 'Turn two in rain', 'Same approach in wet conditions. Follow the irregular skyline behind the numbered board.'),
]
WET = [
    ('driver', 'Wet exit · Driver', 'From the seat at 319.4 m. Check the view across the circuit through the trees.'),
    ('chase', 'Wet exit · Chase', 'The same physics tick from behind. Compare the roadside undergrowth and the gaps between trunks.'),
    ('trackside', 'Wet exit · Control', 'The view points down at the kart. The apron, surface and vehicle should stay in place.'),
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('destination', type=Path)
    for stage in ('before', 'after'):
        parser.add_argument(stage, nargs=3, type=Path, metavar='DIR')
    args = parser.parse_args()
    rows = []
    metadata = []
    for i, group in enumerate((HALL, PARK, WET)):
        left, right = args.before[i], args.after[i]
        def settings(folder):
            return Path(str(folder)+'.csv') if group is WET else folder/'frames.txt'
        if settings(left).read_bytes() != settings(right).read_bytes():
            raise ValueError(f'Unmatched settings in {left} and {right}')
        lines = settings(left).read_text().splitlines()
        if group is WET:
            metadata.extend(['ContactView · wetDriver / wetChase / wetTrackside', *lines])
        for name, title, caption in group:
            key = 'wet'+name.capitalize() if group is WET else name
            venue = 'P1 Hindmarsh' if group is HALL else 'Robinson Park'
            rows.append([key, venue+' · '+title, caption])
            if group is not WET:
                metadata.append(next(row for row in lines if row.startswith(name+' ')))
            for source, label in ((left, 'Before'), (right, 'After')):
                target = args.destination/label
                target.mkdir(parents=True, exist_ok=True)
                copyfile(source/(name+'.png'), target/(key+'.png'))
    for label in ('Before', 'After'):
        (args.destination/label/'frames.txt').write_text('\n'.join(metadata)+'\n')
    template = (Path(__file__).resolve().parents[1]/'IndoorReview.html').read_text()
    page = template[:template.index('const views=[')] + 'const views=' + json.dumps(rows, ensure_ascii=False) + ';\n' + template[template.index('const el=id=>'):]
    page = page.replace('Indoor circuit review', 'Venue review · 0.39.2')
    page = page.replace('Indoor venues &nbsp; / &nbsp; Driver view', 'Venue review &nbsp; / &nbsp; 0.39.2')
    page = page.replace('Before · 0.37', 'Before').replace('After · 0.38.1', 'After')
    page = page.replace('21 matched views · 12 venues', f'{len(rows)} matched views · 2 venues')
    page = page.replace('Both versions use the same electric kart, camera transform and session settings.',
                        'Each pair uses the same camera, conditions and updated physics. The final three views share one wet sprint lap sample.')
    (args.destination/'index.html').write_text(page)


if __name__ == '__main__':
    main()
