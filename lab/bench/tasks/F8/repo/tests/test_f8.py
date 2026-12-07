import unittest
from convert import convert


class T(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("gal2l", 1), 3.7854, places=3)
        self.assertAlmostEqual(convert("gal2l", 2), 7.5708, places=3)
