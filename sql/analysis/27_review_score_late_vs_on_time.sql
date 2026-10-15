-- Question: How much lower do customers rate late deliveries than on-time deliveries?
-- Primary definition compares calendar dates; the timestamp definition is shown as a sensitivity check.
WITH reviewed AS (
    SELECT
        review_score,
        delivered_late                                     AS late_calendar_day,
        delivered_customer_ts > estimated_delivery_date    AS late_timestamp
    FROM analytics.fact_orders
    WHERE is_delivered AND review_score IS NOT NULL
),
by_definition AS (
    SELECT 'Calendar day (primary)' AS late_definition,
           CASE WHEN late_calendar_day THEN 'Late' ELSE 'On time' END AS delivery_status,
           review_score
    FROM reviewed
    UNION ALL
    SELECT 'Timestamp (sensitivity)',
           CASE WHEN late_timestamp THEN 'Late' ELSE 'On time' END,
           review_score
    FROM reviewed
),
summary AS (
    SELECT
        late_definition,
        delivery_status,
        COUNT(*)                                                         AS reviewed_orders,
        AVG(review_score)                                                AS avg_review_score,
        100.0 * COUNT(*) FILTER (WHERE review_score <= 2) / COUNT(*)     AS pct_1_or_2_stars,
        100.0 * COUNT(*) FILTER (WHERE review_score = 5) / COUNT(*)      AS pct_5_stars
    FROM by_definition
    GROUP BY late_definition, delivery_status
)
SELECT
    late_definition,
    delivery_status,
    reviewed_orders,
    ROUND(avg_review_score, 3)  AS avg_review_score,
    ROUND(pct_1_or_2_stars, 2)  AS pct_1_or_2_stars,
    ROUND(pct_5_stars, 2)       AS pct_5_stars,
    ROUND(avg_review_score - MAX(avg_review_score) FILTER (WHERE delivery_status = 'On time')
          OVER (PARTITION BY late_definition), 3) AS gap_vs_on_time
FROM summary
ORDER BY late_definition, delivery_status DESC;
