-- Question: Each month, how many active customers were new versus returning, and what share of GMV came from returning customers?
-- Returning = the customer's first delivered order was in an earlier month.
WITH orders_with_cohort AS (
    SELECT
        o.purchase_month,
        o.customer_unique_id,
        o.order_value,
        c.cohort_month
    FROM analytics.fact_orders o
    JOIN analytics.dim_customer c USING (customer_unique_id)
    WHERE o.is_delivered
      AND o.purchase_month BETWEEN DATE '2017-01-01' AND DATE '2018-08-01'
)
SELECT
    purchase_month,
    COUNT(DISTINCT customer_unique_id) FILTER (WHERE cohort_month = purchase_month) AS new_customers,
    COUNT(DISTINCT customer_unique_id) FILTER (WHERE cohort_month < purchase_month) AS returning_customers,
    ROUND(100.0 * COUNT(DISTINCT customer_unique_id) FILTER (WHERE cohort_month < purchase_month)
          / COUNT(DISTINCT customer_unique_id), 2)                                 AS returning_customer_pct,
    ROUND(100.0 * SUM(order_value) FILTER (WHERE cohort_month < purchase_month)
          / SUM(order_value), 2)                                                   AS returning_gmv_pct
FROM orders_with_cohort
GROUP BY purchase_month
ORDER BY purchase_month;
