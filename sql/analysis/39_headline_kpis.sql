-- Question: What are the headline KPIs for the whole dataset?
-- Order and customer counts cover every status; value, delivery and review figures cover delivered orders.
WITH delivered AS (
    SELECT *
    FROM analytics.fact_orders
    WHERE is_delivered
)
SELECT
    (SELECT COUNT(*) FROM analytics.fact_orders)                         AS orders_placed,
    (SELECT COUNT(*) FROM analytics.dim_customer)                        AS unique_customers,
    (SELECT MIN(purchase_date) FROM analytics.fact_orders)               AS first_order_date,
    (SELECT MAX(purchase_date) FROM analytics.fact_orders)               AS last_order_date,
    COUNT(*)                                                             AS delivered_orders,
    COUNT(DISTINCT customer_unique_id)                                   AS customers_with_delivered_order,
    ROUND(SUM(order_value), 2)                                           AS gmv,
    ROUND(AVG(order_value), 2)                                           AS aov,
    ROUND(AVG(review_score), 3)                                          AS avg_review_score,
    ROUND(100.0 * COUNT(review_score) / COUNT(*), 2)                    AS reviewed_pct,
    ROUND(100.0 * AVG(delivered_late::INT), 2)                           AS late_rate_pct,
    ROUND(AVG(delivery_days), 2)                                         AS avg_delivery_days,
    (SELECT ROUND(100.0 * AVG((frequency >= 2)::INT), 2) FROM analytics.customer_rfm) AS repeat_customer_pct
FROM delivered;
