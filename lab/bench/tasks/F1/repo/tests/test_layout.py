import re
import unittest
from convert.registry import REG

class T(unittest.TestCase):
    def test_speed_converters_live_in_speed(self):
        for name, fn in REG.items():
            if re.search(r"(ph|ps)$", name):
                self.assertEqual(fn.__module__, "convert.speed", name)
