import unittest
from textkit.slug import slugify

class H(unittest.TestCase):
    def test_cases(self):
        self.assertEqual(slugify("--x--"), "x")
        self.assertEqual(slugify("A1 B2"), "a1-b2")
        self.assertEqual(slugify(""), "")
        self.assertEqual(slugify("a_b"), "a-b")
        self.assertEqual(slugify("***"), "")
        self.assertEqual(slugify("One   Two...Three"), "one-two-three")
