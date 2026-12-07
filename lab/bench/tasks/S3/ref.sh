sed -i 's/^PAGE_SIZE = .*/PAGE_SIZE = 50/' shop/config.py
cat > shop/paging.py <<'EOF'
from . import config


def paginate(items, page):
    """The items on a 1-based page."""
    start = (page - 1) * config.PAGE_SIZE
    return list(items[start:start + config.PAGE_SIZE])
EOF
