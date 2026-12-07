import unittest
from shop import config
from shop.paging import paginate

class H(unittest.TestCase):
    def test_follows_config(self):
        old = config.PAGE_SIZE
        config.PAGE_SIZE = 10
        try:
            self.assertEqual(paginate(list(range(25)), 3), [20, 21, 22, 23, 24])
            self.assertEqual(len(paginate(list(range(25)), 1)), 10)
        finally:
            config.PAGE_SIZE = old

    def test_beyond(self):
        self.assertEqual(paginate(list(range(5)), 2), [])
        self.assertEqual(paginate(list(range(60)), 2), list(range(50, 60)))
