import unittest
from convert import convert


class H(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("l2gal", 3.785), 0.9999, places=3)
        self.assertAlmostEqual(convert("l2gal", 100), 26.4172, places=3)
        self.assertAlmostEqual(convert("l2gal", 0), 0.0, places=3)
