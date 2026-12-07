import unittest
from convert import convert


class T(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("cm2in", 100), 39.3701, places=3)
        self.assertAlmostEqual(convert("cm2in", 2.54), 1.0, places=3)
