cat >> convert/converters.py <<'EOF'


def km2mi(x):
    return round(x * 0.621371, 4)


register("km2mi", km2mi)
EOF
