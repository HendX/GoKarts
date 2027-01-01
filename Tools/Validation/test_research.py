"""Run with python3 -B Tools/Validation/test_research.py."""
import csv
import math
import json
import re
import unittest
import drift_video
import deck_review
import research as audit


class PolicyTests(unittest.TestCase):
    def setUp(self):
        raw = json.loads((audit.DATA/'evidence.json').read_text())
        self.sources = raw['sources']
        self.models = raw['models']
        self.retired = raw['retired_models']

    def test_deck_report(self):
        self.assertEqual(deck_review.report(),(audit.DATA/'deck-review.svg').read_text())

    def test_powerplay_bridges(self):
        # Regression against the six supplied drawings. The numerical
        # clearance is an engineering check, not a measured venue height.
        with (audit.DATA/'sequences.csv').open() as f:
            sequences = list(csv.DictReader(f))
        for name, order in [('Bibra Lake','LLLLRLRRL'), ('Joondalup','RLLLLRLRLRRL'), ('Malaga','LLLLLRRRL'),
                            ('Braybrook', 'LLLRLLRLRRRL'), ('Campbellfield', 'RRRRRLLLR'), ('Moorabbin', 'LLRLLLRRRL')]:
            self.assertEqual([(r['reverse'],r['model_turns']) for r in sequences if r['name']==name],
                             [('false',order)])
            with (audit.DATA/(name+'.csv')).open() as f:
                road = [tuple(float(r[k]) for k in ('x','y','height','width')) for r in csv.DictReader(f)]
            self.assertEqual(len(road),400)
            crossings = 0
            for i,(x,y,z,w) in enumerate(road):
                u,v,_,_ = road[(i+1)%len(road)]
                for j in range(i+32,min(i+len(road)-31,len(road))):
                    a,b,h,k = road[j]
                    if math.hypot(x-a,y-b) >= (w+k)/2:
                        continue
                    self.assertGreater(abs(z-h),2.5,(name,i,j))
                    c,d,_,_ = road[(j+1)%len(road)]
                    def side(px,py,qx,qy,rx,ry):
                        return (qx-px)*(ry-py)-(qy-py)*(rx-px)
                    if (side(x,y,u,v,a,b)*side(x,y,u,v,c,d)<0 and
                            side(a,b,c,d,x,y)*side(a,b,c,d,u,v)<0):
                        self.assertGreater(z,h)
                        crossings += 1
            self.assertEqual(crossings,2,name)

    def test_kingston_plan_order_and_rail_clearance(self):
        # Compare the actual game export with selected points in the supplied
        # illustration. This guards trace drift, not real-world accuracy.
        scale = float((audit.DATA/'kingston-scale.txt').read_text())
        with (audit.DATA/'kingston.csv').open() as f:
            rows = [{k:float(v) for k,v in row.items()} for row in csv.DictReader(f)]
        points = [(613+r['x']/scale,630-r['y']/scale) for r in rows]
        previous = -1
        for anchor in [(613,630),(959,340),(887,65),(817,310),(600,496),
                       (380,350),(450,231),(592,361),(634,150),(505,65),
                       (238,350),(395,630)]:
            i = min(range(len(rows)), key=lambda j:math.dist(points[j],anchor))
            self.assertLess(math.dist(points[i],anchor),10,anchor)
            self.assertGreater(i,previous)
            previous = i
        self.check_rail_faces(rows)

    def check_rail_faces(self,rows):
        for side in (-1,1):
            edge = [(r['x']-side*r['forward_y']*r['width']/2,
                     r['y']+side*r['forward_x']*r['width']/2) for r in rows]
            for i,r in enumerate(rows):
                dx,dy = (edge[i][j]-edge[i-1][j] for j in (0,1))
                self.assertGreater(dx*r['forward_x']+dy*r['forward_y'],0,r['station'])

    def test_oxley_plan_is_custom_and_closed_without_rail_folds(self):
        name = 'Oxley · May 2026 · Custom clockwise'
        self.assertNotIn('direction',self.models[name]['evidence'])
        self.assertNotIn('length',self.models[name]['evidence'])
        scale = float((audit.DATA/'oxley-scale.txt').read_text())
        with (audit.DATA/'oxley.csv').open() as f:
            rows = [{k:float(v) for k,v in row.items()} for row in csv.DictReader(f)]
        points = [(312-r['y']/scale,785-r['x']/scale) for r in rows]
        previous = -1
        for anchor in [(312,785),(205,300),(635,132),(1075,224),(815,322),
                       (678,378),(815,435),(1042,795),(941,1128),(710,592),
                       (530,850),(400,1067)]:
            i = min(range(len(rows)), key=lambda j:math.dist(points[j],anchor))
            self.assertLess(math.dist(points[i],anchor),10,anchor)
            self.assertGreater(i,previous)
            previous = i
        self.check_rail_faces(rows)

    def test_victorian_map_returns_and_clearance(self):
        cases = [
            ('thomastown', (346,585), -1, [(97,491),(159,436),(308,522),(451,480),
               (151,352),(187,163),(286,302),(363,302),(425,100),(540,132),
               (442,196),(539,266),(448,340),(550,442),(452,585)]),
            ('bayswater-customanticlockwise', (375,521), 1, [(443,521),(458,450),
               (357,484),(259,336),(302,286),(340,391),(412,432),(505,338),
               (383,91),(271,80),(359,139),(465,223),(381,352),(426,215),
               (222,91),(182,121),(338,216),(353,262),(215,272),(220,409)])
        ]
        for stem,origin,axis,anchors in cases:
            scale = float((audit.DATA/f'{stem}-scale.txt').read_text())
            with (audit.DATA/f'{stem}.csv').open() as f:
                rows = [{k:float(v) for k,v in row.items()} for row in csv.DictReader(f)]
            self.check_rail_faces(rows)
            points = [(origin[0]+axis*r['x']/scale,origin[1]-axis*r['y']/scale) for r in rows]
            previous = -1
            for anchor in anchors:
                i = min(range(len(rows)),key=lambda j:math.dist(points[j],anchor))
                self.assertLess(math.dist(points[i],anchor),12,(stem,anchor))
                self.assertGreater(i,previous)
                previous = i

    def test_moore_park_fixed_routes(self):
        # Compare the exported simulator path with ordered diagram landmarks.
        # Pixel tolerances catch trace regressions, not real-world error.
        cases = [
            ('main2024', (392,364), [(440,326),(276,251),(585,286),(492,582),(744,500),
                                    (588,706),(380,465),(280,709),(129,657),(250,525),(120,430)]),
            ('infield', (406,359), [(455,330),(286,250),(605,286),(509,587),(765,505),
                                    (600,721),(350,468),(286,517),(329,570),(362,610),(247,667),(212,430)]),
            ('sprint', (55,266), [(118,185),(283,232),(164,315),(515,390),(700,550),
                                  (637,694),(495,472),(390,684),(55,642),(225,596),(308,544),(104,498)])
        ]
        for stem,origin,anchors in cases:
            scale = float((audit.DATA/f'moorepark-{stem}-scale.txt').read_text())
            with (audit.DATA/f'moorepark-{stem}.csv').open() as f:
                rows = [{k:float(v) for k,v in row.items()} for row in csv.DictReader(f)]
            self.check_rail_faces(rows)
            # Undo KartSiteFrame including the projection of the stripe
            # onto the slightly angled Infield finish straight.
            axis = {'main2024':1, 'infield':complex(396*1.035-265,364*1.035-10-359),
                    'sprint':-1j}[stem]
            axis /= abs(axis)
            beam = complex(*origin)
            if stem == 'infield':
                anchor = complex(265,359)
                beam = anchor + ((beam-anchor)/axis).real*axis
            projected = [beam + axis*complex(r['x'],-r['y'])/scale for r in rows]
            points = [(z.real,z.imag) for z in projected]
            previous = -1
            for anchor in anchors:
                i = min(range(len(rows)),key=lambda j:math.dist(points[j],anchor))
                self.assertLess(math.dist(points[i],anchor),12,(stem,anchor))
                self.assertGreater(i,previous)
                previous = i

    def test_every_output_current(self):
        for path, text in audit.build().items():
            self.assertEqual(path.read_text(), text)

    def test_offline_study_requires_filmed_order_and_uses_the_reviewed_trace(self):
        study = self.models[audit.DRIFT]
        self.assertIn(study['supersedes'], self.retired)
        self.assertNotIn(study['supersedes'], self.models)
        self.assertEqual([name for name, m in self.models.items() if m.get('access') == audit.STUDY],
                         [audit.DRIFT])
        audit.validate_model(audit.DRIFT, study, self.sources)
        for change in [dict(status='provisional'), dict(evidence={**study['evidence'], 'closure': None})]:
            with self.assertRaises(ValueError):
                audit.validate_model(audit.DRIFT, {**study, **change}, self.sources)
        src = (audit.ROOT/'Sources/RacingCore/DriftStudy.swift').read_text()
        guide = src.split('static let observations: [V] = [')[1].split(']')[0]
        with (audit.ROOT/'Validation/Rentals/drift-path.csv').open() as f:
            points = [(row['relative_x'], row['relative_y']) for row in csv.DictReader(f)]
        self.assertEqual(re.findall(r'V\(([-\d.]+), ([-\d.]+)\)', guide), points)

    def test_no_coverage_promotion(self):
        drift = self.retired['Drift City · Elizabeth South']
        self.assertIsNone(audit.assess(drift,self.sources)['accuracy_pct'])
        drift.pop('topology_conflict', None)  # Test the evidence gate in isolation.
        drift.update(status='provisional',frame='175 m building',display='estimate',basis='image estimate')
        for _, fields in audit.criteria(drift).values():
            for field in fields:
                drift['evidence'][field]='drift-city-elizabeth.2'
        self.assertAlmostEqual(audit.assess(drift,self.sources)['coverage_pct'],100)
        with self.assertRaises(ValueError):
            audit.validate_model('Drift City · Elizabeth South',drift,self.sources)
        drift['evidence']['centreline']='p1.plan'
        with self.assertRaises(ValueError):
            audit.validate_model('Drift City · Elizabeth South',drift,self.sources)

    def test_credible_footage_can_rule_out_a_model(self):
        name = 'Drift City · Elizabeth South'
        drift = self.retired[name]
        ref = drift_video.SOURCE
        self.assertEqual(drift['evidence']['closure'], ref)
        self.assertEqual(drift['topology_conflict']['source'], ref)
        self.assertNotIn('centreline', drift['evidence'])
        self.assertNotIn('direction', drift['evidence'])
        # Even a future trace meeting the positive-evidence rules cannot
        # bypass the mismatch without an explicit resolution.
        self.sources['example'] = dict(kind='trace record', confidence='medium', supports=[name])
        drift['evidence']['centreline'] = 'example'
        drift.update(status='provisional', frame='fixture', display='estimate', basis='image estimate')
        with self.assertRaisesRegex(ValueError, 'unresolved topology conflict'):
            audit.validate_model(name, drift, self.sources)
        drift.pop('topology_conflict')
        audit.validate_model(name, drift, self.sources)

    def test_drift_city_camera_study(self):
        # Normalised shape repeatability is not independent positional evidence.
        from DriftCity import render
        import bisect
        import math
        import tempfile
        from pathlib import Path
        import shutil
        source = self.sources[drift_video.SOURCE]
        rec = source['spatial_review']
        self.assertFalse(rec['independent_metric_control'])
        folder = audit.ROOT / 'Validation/Rentals'
        data = json.loads((audit.ROOT / rec['diagnostics']).read_text())
        self.assertEqual(data['source'], drift_video.SOURCE)
        self.assertEqual(data['sample_period_s'], 9/source['measurements']['fps'])
        with (audit.ROOT / rec['estimate']).open() as file:
            stations = list(csv.reader(file))[1:]
        self.assertEqual(len(stations), 101)
        for i, row in enumerate(stations):
            self.assertEqual(int(row[0]), i)
            self.assertEqual(list(map(float,row[1:4])), data['estimate'][i])
        render.landmarks(data,folder/'drift-matches.csv')
        intervals = []
        for role,n in (('fit',3),('check',4)):
            passes = [p for p in data['passes'] if p['role']==role]
            self.assertEqual(len(passes),n)
            self.assertEqual([[p['start_s'],p['end_s']] for p in passes],rec[role+'_windows_s'])
            for p in passes:
                intervals.append((p['start_s'],p['end_s']))
                a,b = p['stripe_frames']
                arc = p['station']
                self.assertEqual((len(arc)-1)*9,b-a)
                self.assertEqual((arc[0],arc[-1]),(0,100))
                self.assertTrue(all(x<y for x,y in zip(arc,arc[1:])))
                self.assertEqual(len(arc),len(p['aligned']))
                for which in ('free','tied'):
                    xyz = p[which]['xyz']
                    self.assertEqual(len(xyz),len(arc))
                    length = sum(math.dist(x[:2],y[:2]) for x,y in zip(xyz,xyz[1:]))
                    self.assertAlmostEqual(length,100,delta=.003)
                    self.assertAlmostEqual(math.dist(xyz[0][:2],xyz[-1][:2]),p[which]['gap'],delta=.001)
                errors=[]
                for i,ref in enumerate(data['estimate']):
                    j = min(len(arc)-1,bisect.bisect_right(arc,i))
                    u = (i-arc[j-1])/(arc[j]-arc[j-1])
                    x,y = p['aligned'][j-1:j+1]
                    pt = [a+(b-a)*u for a,b in zip(x[:2],y[:2])]
                    errors.append(math.dist(pt,ref[:2]))
                self.assertAlmostEqual(p['rms'], math.sqrt(sum(v*v for v in errors)/101),delta=.001)
                self.assertAlmostEqual(p['maximum'],max(errors),delta=.001)
                self.assertEqual(p['largest_at'],errors.index(max(errors)))
        intervals.sort()
        self.assertTrue(all(x[1]<y[0] for x,y in zip(intervals,intervals[1:])))
        with tempfile.TemporaryDirectory() as temp:
            dest = Path(temp)
            shutil.copy(audit.ROOT / rec['diagnostics'], dest)
            render.write(dest)
            for k in ['diagram','viewer']:
                path = audit.ROOT / rec[k]
                self.assertEqual(path.read_bytes(),(dest/path.name).read_bytes())

    def test_clip_landmarks_are_independent(self):
        scores = [100]*75
        scores[3], scores[4], scores[70] = 9, 8, 12
        # A later station appears too early. Do not force the expected order.
        a, b = [100]*75, [100]*75
        a[40], b[30] = 0, 0
        result = list(drift_video.matches(dict(stripe=scores, climb=a, drop=b)))
        self.assertEqual(len(result), 1)
        self.assertEqual(result[0][:4], ['0.4','4.0','3.0','7.0'])
        self.assertEqual(result[0][-1], 'inspect')

    def test_observed_clip_index(self):
        source = self.sources[drift_video.SOURCE]
        with (audit.ROOT/source['repeat_views']).open() as f:
            rows = list(csv.DictReader(f))
        self.assertEqual(len(rows), 25)
        self.assertEqual(rows[0]['stripe_s'], '18.8')
        self.assertEqual(rows[-1]['return_s'], '467.7')
        for i,row in enumerate(rows):
            ticks = [float(row[k+'_s']) for k in drift_video.VIEWS] + [float(row['return_s'])]
            self.assertTrue(all(a < b for a,b in zip(ticks, ticks[1:])))
            if i:
                self.assertEqual(rows[i-1]['return_s'], row['stripe_s'])

    def test_unavailable_video_and_missing_timestamps(self):
        m=self.models['OZ EKARTS · Holden Hill · Indoor']
        m['evidence']['direction']='oz.lead'
        with self.assertRaises(ValueError):
            audit.assess(m,self.sources)
        self.sources['p1.lap']['timeline']={}
        with self.assertRaises(ValueError):
            audit.validate_source('p1.lap',self.sources['p1.lap'])

    def test_indoor_unknown_and_missing_data_differ(self):
        model=dict(environment='indoor',evidence={'length':'p1.1'})
        result=audit.assess(model,self.sources)
        self.assertEqual(result['coverage_pct'],5.26)
        self.assertEqual(result['tested_pct'],0)
        self.assertNotIn('district',result['components'])
        self.assertIn('grade',result['components']['vertical']['missing'])
        self.assertIsNone(result['accuracy_pct'])
        self.assertEqual(result['possible_pass_pct'],[0,100])

    def test_controlled_example_independent_measurement_and_duplicate_lineage(self):
        # Synthetic fixture only. No actual measurements added to the catalogue.
        self.sources['control']=dict(lineage='survey',kind='survey',confidence='high')
        model=dict(environment='outdoor',evidence={'length':'control','width':'control'},leads=[])
        test=dict(reference='control',fit=['p1.plan'],units='m',method='synthetic',samples=[1],
                  error=-1,tolerance=1,predeclared=True,justification='test')
        model['tests']=dict(length=test,width=dict(test,error=1.01))
        out=audit.assess(model,self.sources)
        self.assertEqual(out['tested_pct'],10)
        self.assertEqual(out['accuracy_pct'],50)
        self.assertEqual(out['possible_pass_pct'],[5,95])
        self.sources['control']['lineage']=self.sources['p1.plan']['lineage']
        with self.assertRaises(ValueError):
            audit.assess(model,self.sources)

    def test_distances_are_event_scoped_and_never_score_the_fit(self):
        report=json.loads(audit.build()[audit.DATA/'assessments.json'])
        track=report['models']['Monarto · B Track']
        self.assertEqual(track['conflicting_lengths_m'],[840,860])
        self.assertIn(-20,[item['model_minus_reference_m'] for item in track['event_comparisons_only']])
        self.assertIsNone(track['assessment']['accuracy_pct'])
        self.assertEqual(track['directions']['reverse']['use'],'provisional ACW')
        self.assertEqual(report['models']['P1 Hindmarsh']['directions']['reverse']['use'],'custom only')
        self.assertNotIn('reverse',report['models']['Nuriootpa · Robinson Park']['directions'])

    def test_reverse_and_omissions(self):
        rows=audit.keyed(audit.DATA/'routes-After.csv')
        turns=audit.keyed(audit.DATA/'sequences.csv')
        turns['P1 Hindmarsh','true']['model_turns']='L'*13
        with self.assertRaisesRegex(ValueError,'reverse order'):
            audit.check_inventory(self.models,rows,turns)
        del turns['P1 Hindmarsh','true']
        with self.assertRaisesRegex(ValueError,'Incomplete inventory'):
            audit.check_inventory(self.models,rows,turns)


if __name__ == '__main__':
    unittest.main()
