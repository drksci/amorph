cat >> convert/converters.py <<'EOF'


def gal2l(x):
    return round(x * 3.78541, 4)


register("gal2l", gal2l)
EOF
