-- Question: How are all orders distributed across order statuses?
SELECT
    order_status,
    COUNT(*)                                            AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct_of_orders,
    COUNT(*) FILTER (WHERE is_delivered)                AS orders_with_delivery_date
FROM analytics.fact_orders
GROUP BY order_status
ORDER BY orders DESC;
