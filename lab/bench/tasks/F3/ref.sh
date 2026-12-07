cat >> convert/converters.py <<'EOF'


def l2gal(x):
    return round(x * 0.264172, 4)


register("l2gal", l2gal)
EOF
