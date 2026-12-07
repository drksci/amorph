import unittest
from convert import convert


class T(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("l2gal", 10), 2.6417, places=3)
        self.assertAlmostEqual(convert("l2gal", 1), 0.2642, places=3)
