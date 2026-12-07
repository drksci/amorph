import unittest
from convert import convert


class T(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("kph2mps", 36), 10.0, places=3)
        self.assertAlmostEqual(convert("kph2mps", 18), 5.0, places=3)
