import unittest
from convert import convert

class T(unittest.TestCase):
    def test_cases(self):
        self.assertEqual(convert("m2ft", 10), 32.8084)
        self.assertEqual(convert("c2f", 100), 212.0)
        self.assertEqual(convert("mph2kph", 10), 16.0934)
