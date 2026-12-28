from psycopg.rows import dict_row
from psycopg_pool import ConnectionPool

from .config import settings

# A small pool of reusable connections. It is opened/closed in main.py (lifespan).
# Usage:  with pool.connection() as conn:  conn.execute("SELECT ...")
# The block commits on success and rolls back if an error is raised.
pool = ConnectionPool(
    conninfo=settings.database_url,
    min_size=1,
    max_size=10,
    kwargs={"row_factory": dict_row},
    check=ConnectionPool.check_connection,
    open=False,
)
