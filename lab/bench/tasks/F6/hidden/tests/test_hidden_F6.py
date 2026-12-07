import unittest
from convert import convert


class H(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("kph2mps", 0), 0.0, places=3)
        self.assertAlmostEqual(convert("kph2mps", 100), 27.7778, places=3)
        self.assertAlmostEqual(convert("kph2mps", 7.2), 2.0, places=3)
