import unittest
from convert import convert


class T(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("f2c", 212), 100.0, places=3)
        self.assertAlmostEqual(convert("f2c", 32), 0.0, places=3)
