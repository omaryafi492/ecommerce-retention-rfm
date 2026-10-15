-- Question: Which customer states have the slowest and least reliable deliveries?
WITH state_delivery AS (
    SELECT
        c.state,
        COUNT(*)                         AS delivered_orders,
        AVG(o.delivery_days)             AS avg_delivery_days,
        AVG(o.estimated_days)            AS avg_estimated_days,
        100.0 * AVG(o.delivered_late::INT) AS late_rate_pct,
        AVG(o.review_score)              AS avg_review_score,
        AVG(o.freight_value)             AS avg_freight
    FROM analytics.fact_orders o
    JOIN analytics.dim_customer c USING (customer_unique_id)
    WHERE o.is_delivered
    GROUP BY c.state
)
SELECT
    ROW_NUMBER() OVER (ORDER BY late_rate_pct DESC, state) AS late_rate_rank,
    state,
    delivered_orders,
    ROUND(avg_delivery_days, 2)  AS avg_delivery_days,
    ROUND(avg_estimated_days, 2) AS avg_estimated_days,
    ROUND(late_rate_pct, 2)      AS late_rate_pct,
    ROUND(avg_review_score, 3)   AS avg_review_score,
    ROUND(avg_freight, 2)        AS avg_freight
FROM state_delivery
ORDER BY late_rate_rank;
