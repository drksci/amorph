cat > shop/orders.py <<'EOF'
def rate(kind):
    return 0.2 if kind == "standard" else 0.05 if kind == "reduced" else 0


def invoice_total(items):
    total = 0
    for price, qty, kind in items:
        total += price * qty * (1 + rate(kind))
    return round(total, 2)


def tax_amount(items):
    total = 0
    for price, qty, kind in items:
        total += price * qty * rate(kind)
    return round(total, 2)


def line_total(price, qty, kind):
    return round(price * qty * (1 + rate(kind)), 2)
EOF
