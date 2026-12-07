cat >> convert/converters.py <<'EOF'


def cm2in(x):
    return round(x * 0.393701, 4)


register("cm2in", cm2in)
EOF
