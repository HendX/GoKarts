"""Offline tests with synthetic geometry. These coordinates are not a trace."""
import io
import unittest
from pooraka_osm import inspect


class PoorakaExtractTest(unittest.TestCase):
    def test_way_semantics_and_missing_nodes(self):
        nodes = ''.join(f'<node id="{i}" lat="{lat}" lon="{lon}"/>' for i,(lat,lon) in
                        enumerate([(-34.814,138.6325),(-34.814,138.6335),(-34.813,138.6325)]))
        def way(i, ids, tag, value):
            seq = ''.join(f'<nd ref="{j}"/>' for j in ids)
            return f'<way id="{i}">{seq}<tag k="{tag}" v="{value}"/></way>'
        xml = (nodes + way(176792037,'0120','leisure','pitch') +
               way(1,'0120','highway','raceway') + way(2,'0130','leisure','track') +
               way(3,'01','highway','raceway') + way(4,'01','highway','residential'))
        result = inspect(io.StringIO(f'<osm>{xml}</osm>'))
        self.assertTrue(result['pitch_present'])
        pitch, loop, broken, link = result['ways']
        self.assertEqual(pitch['role'], 'surface or site')
        self.assertEqual(broken['missing_nodes'], 1)
        self.assertNotIn('way_length_m',broken)
        self.assertAlmostEqual(link['way_length_m'],91.5,delta=0.3)
        self.assertIn('difference_from_393_m',loop)
        for r in (pitch,broken,link):
            self.assertNotIn('difference_from_393_m',r)

    def test_unrelated_export(self):
        with self.assertRaisesRegex(ValueError,'No local nodes'):
            inspect(io.StringIO('<osm><node id="1" lat="-35.5" lon="138.665"/></osm>'))


if __name__ == '__main__':
    unittest.main()
