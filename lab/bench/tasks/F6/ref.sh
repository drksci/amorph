cat >> convert/speed.py <<'EOF'


def kph2mps(x):
    return round(x / 3.6, 4)


register("kph2mps", kph2mps)
EOF
