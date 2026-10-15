"""Database connection helpers.

Connection settings follow the libpq environment variables so the same code
works locally and on any other machine:

    PGHOST (default localhost), PGPORT (default 5432), PGUSER (default postgres),
    PGPASSWORD (default empty), PGDATABASE (default olist)
"""

from __future__ import annotations

import os
from pathlib import Path

import pandas as pd
from sqlalchemy import create_engine, text
from sqlalchemy.engine import URL, Engine

PROJECT_DIR = Path(__file__).resolve().parents[1]
SQL_DIR = PROJECT_DIR / "sql"
ANALYSIS_SQL_DIR = SQL_DIR / "analysis"
PROCESSED_DIR = PROJECT_DIR / "data" / "processed"


def get_engine() -> Engine:
    """Return a SQLAlchemy engine for the Olist database (psycopg 3 driver)."""
    url = URL.create(
        drivername="postgresql+psycopg",
        username=os.environ.get("PGUSER", "postgres"),
        password=os.environ.get("PGPASSWORD") or None,
        host=os.environ.get("PGHOST", "localhost"),
        port=int(os.environ.get("PGPORT", "5432")),
        database=os.environ.get("PGDATABASE", "olist"),
    )
    return create_engine(url)


def read_sql_file(path: Path) -> str:
    return Path(path).read_text(encoding="utf-8")


def query_question(path: Path) -> str:
    """Return the business question from the first comment line of an analysis file."""
    first_line = read_sql_file(path).splitlines()[0]
    return first_line.removeprefix("--").strip().removeprefix("Question:").strip()


def run_query(engine: Engine, sql: str) -> pd.DataFrame:
    with engine.connect() as conn:
        return pd.read_sql_query(text(sql), conn)


def run_sql_file(engine: Engine, path: Path) -> pd.DataFrame:
    return run_query(engine, read_sql_file(path))


def analysis_files() -> list[Path]:
    return sorted(ANALYSIS_SQL_DIR.glob("[0-9][0-9]_*.sql"))
