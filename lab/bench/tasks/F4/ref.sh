cat >> convert/converters.py <<'EOF'


def f2c(x):
    return round((x - 32) * 5 / 9, 4)


register("f2c", f2c)
EOF
