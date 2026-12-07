import unittest
from convert import convert


class H(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("oz2g", 16), 453.592, places=3)
        self.assertAlmostEqual(convert("oz2g", 0.5), 14.1748, places=3)
        self.assertAlmostEqual(convert("oz2g", 0), 0.0, places=3)
