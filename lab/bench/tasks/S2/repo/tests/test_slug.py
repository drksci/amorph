import unittest
from textkit.slug import slugify

class T(unittest.TestCase):
    def test_cases(self):
        self.assertEqual(slugify("Hello, World!"), "hello-world")
        self.assertEqual(slugify("  A  b "), "a-b")
