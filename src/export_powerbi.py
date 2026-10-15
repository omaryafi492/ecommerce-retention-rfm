"""Export the star schema to CSV files for the Power BI report (powerbi/data/).

Usage (from the project folder):
    python src/export_powerbi.py

Boolean flags are exported as 0/1 integers so DAX measures can SUM them.
Free-text review comments and the geolocation table are left out to keep the
files small; neither is used by the report.
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from db import ANALYSIS_SQL_DIR, PROJECT_DIR, get_engine, run_query, run_sql_file  # noqa: E402

OUTPUT_DIR = PROJECT_DIR / "powerbi" / "data"

EXPORTS: dict[str, str] = {
    "dim_date": """
        SELECT date_key, year, quarter, month, month_name, year_month, month_start,
               day_of_month, day_of_week, day_name, is_weekend::INT AS is_weekend, iso_week
        FROM analytics.dim_date
        ORDER BY date_key
    """,
    "dim_customer": """
        SELECT customer_unique_id, zip_code_prefix, city, state, first_order_date,
               first_delivered_order_date, cohort_month, total_orders, delivered_orders
        FROM analytics.dim_customer
        ORDER BY customer_unique_id
    """,
    "dim_product": """
        SELECT product_id, category_name, category_name_pt, photos_qty, weight_g,
               length_cm, height_cm, width_cm
        FROM analytics.dim_product
        ORDER BY product_id
    """,
    "dim_seller": """
        SELECT seller_id, zip_code_prefix, city, state
        FROM analytics.dim_seller
        ORDER BY seller_id
    """,
    "dim_delay_band": """
        SELECT * FROM (VALUES
            (1, 'More than 20 days early', 0),
            (2, '11 to 20 days early', 0),
            (3, '6 to 10 days early', 0),
            (4, '1 to 5 days early', 0),
            (5, 'On estimated date', 0),
            (6, '1 to 3 days late', 1),
            (7, '4 to 7 days late', 1),
            (8, '8 to 14 days late', 1),
            (9, 'More than 14 days late', 1)
        ) AS t(delay_band_order, delay_band, is_late)
    """,
    "fact_orders": """
        SELECT
            order_id,
            customer_unique_id,
            order_status,
            purchase_date,
            delivered_date,
            estimated_delivery_date,
            is_delivered::INT                  AS is_delivered,
            delivered_late::INT                AS delivered_late,
            delivery_days,
            estimated_days,
            delay_days,
            CASE
                WHEN delay_days IS NULL THEN NULL
                WHEN delay_days < -20 THEN 1
                WHEN delay_days < -10 THEN 2
                WHEN delay_days < -5  THEN 3
                WHEN delay_days < 0   THEN 4
                WHEN delay_days = 0   THEN 5
                WHEN delay_days <= 3  THEN 6
                WHEN delay_days <= 7  THEN 7
                WHEN delay_days <= 14 THEN 8
                ELSE 9
            END                                AS delay_band_order,
            delivered_order_seq,
            item_count,
            items_value,
            freight_value,
            order_value,
            payment_value,
            payment_installments,
            main_payment_type,
            review_score
        FROM analytics.fact_orders
        ORDER BY purchase_ts, order_id
    """,
    "fact_order_items": """
        SELECT order_id, order_item_id, product_id, seller_id, price, freight_value
        FROM analytics.fact_order_items
        ORDER BY order_id, order_item_id
    """,
    "fact_payments": """
        SELECT order_id, payment_sequential, payment_type, payment_installments, payment_value
        FROM analytics.fact_payments
        ORDER BY order_id, payment_sequential
    """,
    "fact_reviews": """
        SELECT review_id, order_id, review_score, has_comment::INT AS has_comment,
               review_creation_date, is_latest_for_order::INT AS is_latest_for_order
        FROM analytics.fact_reviews
        ORDER BY order_id, review_id
    """,
    "customer_rfm": """
        SELECT customer_unique_id, recency_days, frequency, monetary, r_score, f_score,
               m_score, rfm_code, segment, segment_order
        FROM analytics.customer_rfm
        ORDER BY customer_unique_id
    """,
}


def main() -> int:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    engine = get_engine()
    for name, sql in EXPORTS.items():
        df = run_query(engine, sql)
        for column in df.columns:
            # Keep integer flags and counts as integers even when they contain NULLs
            if df[column].dtype == "float64" and df[column].dropna().mod(1).eq(0).all() and column in {
                "delivered_late", "delay_days", "delay_band_order", "delivered_order_seq",
                "payment_installments", "review_score", "estimated_days", "photos_qty",
                "weight_g", "length_cm", "height_cm", "width_cm",
            }:
                df[column] = df[column].astype("Int64")
        path = OUTPUT_DIR / f"{name}.csv"
        df.to_csv(path, index=False)
        print(f"{name:<18} {len(df):>8,} rows  {path.stat().st_size / 1e6:6.1f} MB")

    # Pre-aggregated cohort table for the retention matrix (same logic as query 13)
    cohort = run_sql_file(engine, ANALYSIS_SQL_DIR / "13_cohort_retention_matrix.sql")
    path = OUTPUT_DIR / "cohort_retention.csv"
    cohort.to_csv(path, index=False)
    print(f"{'cohort_retention':<18} {len(cohort):>8,} rows  {path.stat().st_size / 1e6:6.1f} MB")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
