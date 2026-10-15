-- Question: How many new customers did each monthly cohort bring in, and what did they spend on their first order?
-- Cohort = calendar month of a customer's first delivered order (customer_unique_id).
WITH first_orders AS (
    SELECT customer_unique_id, purchase_month AS cohort_month, order_value
    FROM analytics.fact_orders
    WHERE is_delivered AND delivered_order_seq = 1
)
SELECT
    cohort_month,
    COUNT(*)                   AS new_customers,
    ROUND(AVG(order_value), 2) AS avg_first_order_value,
    ROUND(SUM(order_value), 2) AS first_order_gmv
FROM first_orders
WHERE cohort_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
GROUP BY cohort_month
ORDER BY cohort_month;
