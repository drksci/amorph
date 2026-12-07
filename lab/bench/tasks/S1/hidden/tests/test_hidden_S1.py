import unittest
from textkit.stats import median

class H(unittest.TestCase):
    def test_cases(self):
        self.assertEqual(median([10, 2, 8, 4]), 6)
        self.assertEqual(median([5]), 5)
        self.assertEqual(median([1, 1, 2, 2]), 1.5)
        self.assertEqual(median([-1, -3]), -2)

    def test_no_mutation(self):
        xs = [4, 3, 2, 1]
        median(xs)
        self.assertEqual(xs, [4, 3, 2, 1])
