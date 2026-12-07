import unittest
from convert import convert


class H(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("f2c", 98.6), 37.0, places=3)
        self.assertAlmostEqual(convert("f2c", -40), -40.0, places=3)
        self.assertAlmostEqual(convert("f2c", 0), -17.7778, places=3)
