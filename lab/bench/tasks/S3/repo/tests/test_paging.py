import unittest
from shop import config
from shop.paging import paginate

class T(unittest.TestCase):
    def test_size(self):
        self.assertEqual(config.PAGE_SIZE, 50)
        self.assertEqual(paginate(list(range(120)), 3), list(range(100, 120)))
        self.assertEqual(len(paginate(list(range(120)), 1)), 50)
