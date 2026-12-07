REG = {}


def register(name, fn):
    if name in REG:
        raise ValueError("duplicate converter " + name)
    REG[name] = fn


def convert(name, x):
    return REG[name](x)
