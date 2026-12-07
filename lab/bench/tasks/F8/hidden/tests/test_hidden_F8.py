import unittest
from convert import convert


class H(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("gal2l", 10), 37.8541, places=3)
        self.assertAlmostEqual(convert("gal2l", 0.25), 0.9464, places=3)
        self.assertAlmostEqual(convert("gal2l", 0), 0.0, places=3)
