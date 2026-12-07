cat >> convert/converters.py <<'EOF'


def kg2lb(x):
    return round(x * 2.20462, 4)


register("kg2lb", kg2lb)
EOF
