cat >> convert/converters.py <<'EOF'


def oz2g(x):
    return round(x * 28.3495, 4)


register("oz2g", oz2g)
EOF
