from .registry import register


def mph2kph(x):
    return round(x * 1.609344, 4)


register("mph2kph", mph2kph)
