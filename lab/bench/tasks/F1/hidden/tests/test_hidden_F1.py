import unittest
from convert import convert


class H(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("km2mi", 1), 0.6214, places=3)
        self.assertAlmostEqual(convert("km2mi", 42.195), 26.2188, places=3)
        self.assertAlmostEqual(convert("km2mi", 100), 62.1371, places=3)
