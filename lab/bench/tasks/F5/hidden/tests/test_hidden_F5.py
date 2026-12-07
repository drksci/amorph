import unittest
from convert import convert


class H(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("cm2in", 30), 11.811, places=3)
        self.assertAlmostEqual(convert("cm2in", 0), 0.0, places=3)
        self.assertAlmostEqual(convert("cm2in", 180), 70.8662, places=3)
