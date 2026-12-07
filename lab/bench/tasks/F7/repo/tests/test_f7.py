import unittest
from convert import convert


class T(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("oz2g", 1), 28.3495, places=3)
        self.assertAlmostEqual(convert("oz2g", 2), 56.699, places=3)
