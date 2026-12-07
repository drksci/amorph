import unittest
from shop.orders import invoice_total, tax_amount, line_total, rate

ITEMS = [(10, 2, "standard"), (4, 5, "reduced"), (7, 1, "zero")]

class T(unittest.TestCase):
    def test_totals(self):
        self.assertEqual(invoice_total(ITEMS), 52.0)
        self.assertEqual(tax_amount(ITEMS), 5.0)
        self.assertEqual(line_total(10, 2, "standard"), 24.0)

    def test_rate(self):
        self.assertEqual(rate("standard"), 0.2)
        self.assertEqual(rate("reduced"), 0.05)
        self.assertEqual(rate("anything"), 0)
