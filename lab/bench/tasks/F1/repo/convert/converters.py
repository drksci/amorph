from .registry import register


def m2ft(x):
    return round(x * 3.28084, 4)


register("m2ft", m2ft)


def c2f(x):
    return round(x * 9 / 5 + 32, 4)


register("c2f", c2f)
