import unittest
from convert import convert


class T(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("km2mi", 10), 6.2137, places=3)
        self.assertAlmostEqual(convert("km2mi", 0), 0.0, places=3)
