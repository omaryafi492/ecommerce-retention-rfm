"""Create the PNG charts used in the README from the CSV outputs in data/processed/.

Usage (from the project folder, after src/run_analysis.py):
    python src/make_figures.py
"""

from __future__ import annotations

import sys
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import pandas as pd  # noqa: E402

sys.path.insert(0, str(Path(__file__).resolve().parent))

import charts  # noqa: E402
from db import PROCESSED_DIR, PROJECT_DIR  # noqa: E402

FIGURES_DIR = PROJECT_DIR / "reports" / "figures"


def load(name: str) -> pd.DataFrame:
    return pd.read_csv(PROCESSED_DIR / f"{name}.csv")


def main() -> int:
    FIGURES_DIR.mkdir(parents=True, exist_ok=True)
    figures = {
        "01_monthly_gmv_orders.png": charts.monthly_gmv_and_orders(load("04_monthly_kpis")),
        "02_customer_order_frequency.png": charts.customer_order_frequency(load("08_customer_order_frequency")),
        "03_time_to_second_order.png": charts.time_to_second_order(load("10_time_to_second_order")),
        "04_cohort_retention_heatmap.png": charts.cohort_retention_heatmap(load("13_cohort_retention_matrix")),
        "05_rfm_segments.png": charts.rfm_segments(load("19_rfm_segment_summary")),
        "06_late_rate_by_month.png": charts.late_rate_by_month(load("25_delivery_by_month")),
        "07_review_by_delay_band.png": charts.review_by_delay_band(load("24_delay_distribution_and_reviews")),
        "08_late_rate_by_state.png": charts.late_rate_by_state(load("26_delivery_by_state")),
        "09_repurchase_by_first_order.png": charts.repurchase_by_first_order(
            load("16_repurchase_by_first_order_delivery"), load("17_repurchase_by_first_review_score")
        ),
    }
    for name, fig in figures.items():
        fig.savefig(FIGURES_DIR / name, dpi=160)
        plt.close(fig)
        print(f"saved reports/figures/{name}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
