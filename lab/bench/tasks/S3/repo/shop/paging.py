def paginate(items, page):
    """The items on a 1-based page."""
    start = (page - 1) * 20
    return list(items[start:start + 20])
