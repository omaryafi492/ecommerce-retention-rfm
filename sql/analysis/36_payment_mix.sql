-- Question: Which payment methods do customers use, and how much value does each carry?
WITH delivered_payments AS (
    SELECT p.*
    FROM analytics.fact_payments p
    JOIN analytics.fact_orders o ON o.order_id = p.order_id
    WHERE o.is_delivered
)
SELECT
    payment_type,
    COUNT(*)                                                         AS payment_records,
    COUNT(DISTINCT order_id)                                         AS orders_using_method,
    ROUND(100.0 * COUNT(DISTINCT order_id)
          / (SELECT COUNT(DISTINCT order_id) FROM delivered_payments), 2) AS pct_of_orders,
    ROUND(SUM(payment_value), 2)                                     AS payment_value,
    ROUND(100.0 * SUM(payment_value) / SUM(SUM(payment_value)) OVER (), 2) AS pct_of_value,
    ROUND(AVG(payment_value), 2)                                     AS avg_payment_value,
    ROUND(AVG(payment_installments), 2)                              AS avg_installments
FROM delivered_payments
GROUP BY payment_type
ORDER BY payment_value DESC;
