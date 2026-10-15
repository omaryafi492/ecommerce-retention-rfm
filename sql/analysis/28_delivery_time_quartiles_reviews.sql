-- Question: Do longer delivery times lower review scores even when the order arrives on time?
WITH quartiles AS (
    SELECT
        delivery_days,
        delivered_late,
        review_score,
        NTILE(4) OVER (ORDER BY delivery_days) AS delivery_time_quartile
    FROM analytics.fact_orders
    WHERE is_delivered AND review_score IS NOT NULL
)
SELECT
    delivery_time_quartile,
    MIN(delivery_days)                                                    AS min_delivery_days,
    MAX(delivery_days)                                                    AS max_delivery_days,
    COUNT(*)                                                              AS reviewed_orders,
    ROUND(100.0 * AVG(delivered_late::INT), 2)                            AS late_rate_pct,
    ROUND(AVG(review_score), 3)                                           AS avg_review_score,
    ROUND(AVG(review_score) FILTER (WHERE NOT delivered_late), 3)         AS avg_review_on_time_only
FROM quartiles
GROUP BY delivery_time_quartile
ORDER BY delivery_time_quartile;
