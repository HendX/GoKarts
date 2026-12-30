"""Independent synthetic projection and measurement consistency checks."""
import math
import unittest
import canberra_scale as c


class ScaleTests(unittest.TestCase):
    def test_perspective(self):
        # Camera yawed and pitched over parallel rails, image Y positive down.
        for yaw in [-.3,0,.24]:
            for pitch in [0,.19]:
                def image(x,z):
                    u = x*math.cos(yaw)-z*math.sin(yaw)
                    d = z*math.cos(yaw)+x*math.sin(yaw)
                    v = math.cos(pitch)-d*math.sin(pitch)
                    w = math.sin(pitch)+d*math.cos(pitch)
                    return 430+410*u/w,242+410*v/w
                picks = ('test',0,image(-1,4),image(-1,12),image(4.3,5),image(4.3,15))
                self.assertAlmostEqual(c.estimate(picks,410,0),5.3)
                x,z = c.ground(picks,410,0)(image(-.4,8))
                self.assertAlmostEqual(x,-.4)
                self.assertAlmostEqual(z,8)

    def test_checker_repeatability(self):
        for t in c.checks:
            self.assertEqual(len(c.checks[t][2]),9)
            self.assertLess(c.calibrate(t)[2],.2)

    def test_bounds(self):
        bands = c.sensitivity()
        self.assertEqual(len(bands),6)
        for t,p in c.rails.items():
            self.assertTrue(all(0<=x<860 and 0<=y<484 for x,y in p[2:]),t)
            self.assertGreater(c.estimate(p),0)
            lo,hi = bands[p[0]]
            self.assertTrue(0<lo<hi)


if __name__ == "__main__":
    unittest.main()
