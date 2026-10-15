-- Question: Does the review score a customer gave on the first order predict whether they buy again?
-- Same population and repurchase definition as query 16.
WITH first_orders AS (
    SELECT customer_unique_id, review_score, delivered_customer_ts
    FROM analytics.fact_orders
    WHERE is_delivered AND delivered_order_seq = 1
      AND purchase_date <= DATE '2018-02-28'
),
outcomes AS (
    SELECT
        f.review_score,
        EXISTS (
            SELECT 1 FROM analytics.fact_orders o
            WHERE o.customer_unique_id = f.customer_unique_id
              AND o.is_delivered
              AND o.purchase_ts > f.delivered_customer_ts
        ) AS repurchased
    FROM first_orders f
)
SELECT
    COALESCE(review_score::TEXT, 'No review')                        AS first_order_review_score,
    COUNT(*)                                                         AS customers,
    COUNT(*) FILTER (WHERE repurchased)                              AS repurchased_customers,
    ROUND(100.0 * COUNT(*) FILTER (WHERE repurchased) / COUNT(*), 2) AS repurchase_pct
FROM outcomes
GROUP BY review_score
ORDER BY review_score NULLS LAST;
