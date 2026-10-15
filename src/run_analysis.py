"""Run every query in sql/analysis/ and export each result to data/processed/.

Usage (from the project folder):
    python src/run_analysis.py

Each query is written to data/processed/<query file name>.csv, and an index of
all queries with their business question and row count is written to
data/processed/query_index.csv.
"""

from __future__ import annotations

import sys
import time
from pathlib import Path

import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))

from db import PROCESSED_DIR, analysis_files, get_engine, query_question, run_sql_file


def main() -> int:
    PROCESSED_DIR.mkdir(parents=True, exist_ok=True)
    engine = get_engine()
    files = analysis_files()
    if not files:
        print("No analysis queries found.", file=sys.stderr)
        return 1

    index_rows = []
    for path in files:
        start = time.perf_counter()
        result = run_sql_file(engine, path)
        elapsed = time.perf_counter() - start
        out_path = PROCESSED_DIR / f"{path.stem}.csv"
        result.to_csv(out_path, index=False)
        index_rows.append(
            {
                "query_file": f"sql/analysis/{path.name}",
                "question": query_question(path),
                "rows": len(result),
                "output_file": f"data/processed/{out_path.name}",
            }
        )
        print(f"{path.name:<45} {len(result):>6} rows  {elapsed:6.2f}s")

    pd.DataFrame(index_rows).to_csv(PROCESSED_DIR / "query_index.csv", index=False)
    print(f"\n{len(files)} queries exported to {PROCESSED_DIR.relative_to(PROCESSED_DIR.parents[1])}/")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
