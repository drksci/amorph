import unittest
from pathlib import Path
from shop.orders import invoice_total, tax_amount, line_total, rate

class H(unittest.TestCase):
    def test_behaviour(self):
        self.assertEqual(invoice_total([(3, 3, "standard")]), 10.8)
        self.assertEqual(tax_amount([(3, 3, "reduced")]), 0.45)
        self.assertEqual(line_total(9, 1, "zero"), 9)
        self.assertEqual(rate("zero"), 0)

    def test_one_place(self):
        src = (Path(__file__).resolve().parent.parent / "shop" / "orders.py").read_text()
        self.assertEqual(src.count("0.2"), 1)
        self.assertEqual(src.count("0.05"), 1)
