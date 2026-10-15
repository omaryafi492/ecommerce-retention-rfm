-- Question: How many delivered orders does each customer place over the whole period?
WITH per_customer AS (
    SELECT customer_unique_id, COUNT(*) AS delivered_orders
    FROM analytics.fact_orders
    WHERE is_delivered
    GROUP BY customer_unique_id
)
SELECT
    CASE WHEN delivered_orders >= 4 THEN '4 or more' ELSE delivered_orders::TEXT END AS orders_per_customer,
    COUNT(*)                                                                  AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)                        AS pct_of_customers,
    SUM(delivered_orders)::BIGINT                                             AS orders
FROM per_customer
GROUP BY 1
ORDER BY MIN(delivered_orders);
