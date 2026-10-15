-- Question: How does the number of credit card installments relate to order value?
WITH credit_orders AS (
    SELECT
        o.order_id,
        o.order_value,
        o.review_score,
        MAX(p.payment_installments) AS installments
    FROM analytics.fact_orders o
    JOIN analytics.fact_payments p ON p.order_id = o.order_id AND p.payment_type = 'credit_card'
    WHERE o.is_delivered
    GROUP BY o.order_id, o.order_value, o.review_score
)
SELECT
    CASE
        WHEN installments <= 1  THEN '1'
        WHEN installments <= 3  THEN '2 to 3'
        WHEN installments <= 6  THEN '4 to 6'
        WHEN installments <= 9  THEN '7 to 9'
        ELSE '10 or more'
    END                                                 AS installments_band,
    COUNT(*)                                            AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct_of_credit_card_orders,
    ROUND(AVG(order_value), 2)                          AS avg_order_value,
    PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY order_value) AS median_order_value
FROM credit_orders
GROUP BY 1
ORDER BY MIN(installments);
