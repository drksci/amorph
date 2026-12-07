import unittest
from convert import convert


class H(unittest.TestCase):
    def test_cases(self):
        self.assertAlmostEqual(convert("kg2lb", 0.5), 1.1023, places=3)
        self.assertAlmostEqual(convert("kg2lb", 70), 154.3234, places=3)
        self.assertAlmostEqual(convert("kg2lb", 0), 0.0, places=3)
