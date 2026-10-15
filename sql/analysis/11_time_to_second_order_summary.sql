-- Question: What is the typical gap between first and second order, with and without same-day repeat orders?
WITH ordered AS (
    SELECT
        customer_unique_id,
        ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY purchase_ts, order_id) AS order_number,
        purchase_date - LAG(purchase_date) OVER (PARTITION BY customer_unique_id ORDER BY purchase_ts, order_id)
            AS days_since_previous
    FROM analytics.fact_orders
    WHERE is_delivered
),
gaps AS (
    SELECT 'All repeat customers' AS population, days_since_previous AS days
    FROM ordered WHERE order_number = 2
    UNION ALL
    SELECT 'Excluding same-day second orders', days_since_previous
    FROM ordered WHERE order_number = 2 AND days_since_previous > 0
)
SELECT
    population,
    COUNT(*)                                                          AS customers,
    ROUND(AVG(days), 1)                                               AS mean_days,
    PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY days)                AS p25_days,
    PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY days)                AS median_days,
    PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY days)                AS p75_days,
    ROUND(100.0 * COUNT(*) FILTER (WHERE days <= 90) / COUNT(*), 2)   AS within_90_days_pct
FROM gaps
GROUP BY population
ORDER BY population;
