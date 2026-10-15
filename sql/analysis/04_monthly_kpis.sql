-- Question: How did orders, GMV, average order value and active customers develop month by month?
-- GMV = item price plus freight of delivered orders; AOV = GMV / delivered orders.
-- Window: January 2017 to August 2018 (months before and after are incomplete).
SELECT
    o.purchase_month,
    COUNT(*)                                                         AS orders_placed,
    COUNT(*) FILTER (WHERE o.is_delivered)                           AS delivered_orders,
    ROUND(100.0 * COUNT(*) FILTER (WHERE o.order_status IN ('canceled', 'unavailable'))
          / COUNT(*), 2)                                             AS canceled_or_unavailable_pct,
    ROUND(SUM(o.order_value) FILTER (WHERE o.is_delivered), 2)       AS gmv,
    ROUND(AVG(o.order_value) FILTER (WHERE o.is_delivered), 2)       AS aov,
    COUNT(DISTINCT o.customer_unique_id) FILTER (WHERE o.is_delivered) AS active_customers
FROM analytics.fact_orders o
WHERE o.purchase_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
GROUP BY o.purchase_month
ORDER BY o.purchase_month;
