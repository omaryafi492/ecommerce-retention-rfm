-- Question: Are customers whose first order arrived late less likely to buy again?
-- Repurchase = another delivered order placed after the first order reached the customer.
-- First orders up to February 2018 only, so every customer has at least six months to return.
WITH first_orders AS (
    SELECT customer_unique_id, delivered_late, delivered_customer_ts
    FROM analytics.fact_orders
    WHERE is_delivered AND delivered_order_seq = 1
      AND purchase_date <= DATE '2018-02-28'
),
outcomes AS (
    SELECT
        f.delivered_late,
        EXISTS (
            SELECT 1 FROM analytics.fact_orders o
            WHERE o.customer_unique_id = f.customer_unique_id
              AND o.is_delivered
              AND o.purchase_ts > f.delivered_customer_ts
        ) AS repurchased
    FROM first_orders f
)
SELECT
    CASE WHEN delivered_late THEN 'Late' ELSE 'On time' END   AS first_order_delivery,
    COUNT(*)                                                  AS customers,
    COUNT(*) FILTER (WHERE repurchased)                       AS repurchased_customers,
    ROUND(100.0 * COUNT(*) FILTER (WHERE repurchased) / COUNT(*), 2) AS repurchase_pct
FROM outcomes
GROUP BY delivered_late
ORDER BY first_order_delivery;
