import unittest
from convert import convert


class T(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("kg2lb", 1), 2.2046, places=3)
        self.assertAlmostEqual(convert("kg2lb", 10), 22.0462, places=3)
