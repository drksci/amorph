def invoice_total(items):
    total = 0
    for price, qty, kind in items:
        tax = 0.2 if kind == "standard" else 0.05 if kind == "reduced" else 0
        total += price * qty * (1 + tax)
    return round(total, 2)


def tax_amount(items):
    total = 0
    for price, qty, kind in items:
        tax = 0.2 if kind == "standard" else 0.05 if kind == "reduced" else 0
        total += price * qty * tax
    return round(total, 2)


def line_total(price, qty, kind):
    tax = 0.2 if kind == "standard" else 0.05 if kind == "reduced" else 0
    return round(price * qty * (1 + tax), 2)
