#!/usr/bin/env bash
# Run the full pipeline: load PostgreSQL, run every analysis query, then rebuild
# the figures, the Power BI CSV files, the HTML dashboard and the notebook.
#
# Uses the same PGHOST / PGPORT / PGUSER / PGDATABASE variables as load_data.sh.
# PYTHON can point to a specific interpreter (default: python).
#
# Usage:
#   ./scripts/run_pipeline.sh
#   PGPORT=5433 PYTHON=.venv/bin/python ./scripts/run_pipeline.sh

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PYTHON="${PYTHON:-python}"
JUPYTER="${JUPYTER:-jupyter}"
cd "$PROJECT_DIR"

./scripts/load_data.sh
"$PYTHON" src/run_analysis.py
"$PYTHON" src/make_figures.py
"$PYTHON" src/export_powerbi.py
"$PYTHON" src/build_dashboard.py
"$JUPYTER" nbconvert --to notebook --execute --inplace notebooks/olist_retention_rfm_analysis.ipynb
