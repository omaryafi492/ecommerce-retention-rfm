-- Question: How did the late-delivery rate, delivery time and review score change month by month?
WITH monthly AS (
    SELECT
        purchase_month,
        COUNT(*)                                       AS delivered_orders,
        100.0 * AVG(delivered_late::INT)               AS late_rate_pct,
        AVG(delivery_days)                             AS avg_delivery_days,
        AVG(estimated_days)                            AS avg_estimated_days,
        AVG(review_score)                              AS avg_review_score
    FROM analytics.fact_orders
    WHERE is_delivered
      AND purchase_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
    GROUP BY purchase_month
)
SELECT
    purchase_month,
    delivered_orders,
    ROUND(late_rate_pct, 2)                                       AS late_rate_pct,
    ROUND(late_rate_pct - LAG(late_rate_pct) OVER (ORDER BY purchase_month), 2) AS late_rate_change_pp,
    ROUND(avg_delivery_days, 2)                                   AS avg_delivery_days,
    ROUND(avg_estimated_days, 2)                                  AS avg_estimated_days,
    ROUND(avg_review_score, 3)                                    AS avg_review_score
FROM monthly
ORDER BY purchase_month;
