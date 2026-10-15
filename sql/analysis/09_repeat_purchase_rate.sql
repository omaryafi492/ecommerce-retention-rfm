-- Question: What share of customers buy more than once, and how much revenue do repeat buyers generate?
-- Repeat customer = two or more delivered orders. The all-status figures count every order placed.
WITH delivered AS (
    SELECT customer_unique_id, COUNT(*) AS orders, SUM(order_value) AS gmv
    FROM analytics.fact_orders
    WHERE is_delivered
    GROUP BY customer_unique_id
),
all_status AS (
    SELECT customer_unique_id, COUNT(*) AS orders
    FROM analytics.fact_orders
    GROUP BY customer_unique_id
)
SELECT
    (SELECT COUNT(*) FROM all_status)                                         AS customers_all_statuses,
    (SELECT COUNT(*) FROM all_status WHERE orders = 1)                        AS single_order_customers_all_statuses,
    ROUND(100.0 * (SELECT COUNT(*) FROM all_status WHERE orders = 1)
          / (SELECT COUNT(*) FROM all_status), 2)                             AS single_order_pct_all_statuses,
    COUNT(*)                                                                  AS customers_delivered,
    COUNT(*) FILTER (WHERE orders = 1)                                        AS single_order_customers,
    ROUND(100.0 * COUNT(*) FILTER (WHERE orders = 1) / COUNT(*), 2)           AS single_order_pct,
    COUNT(*) FILTER (WHERE orders >= 2)                                       AS repeat_customers,
    ROUND(100.0 * COUNT(*) FILTER (WHERE orders >= 2) / COUNT(*), 2)          AS repeat_customer_pct,
    ROUND(100.0 * SUM(orders) FILTER (WHERE orders >= 2) / SUM(orders), 2)    AS orders_from_repeat_pct,
    ROUND(100.0 * SUM(gmv) FILTER (WHERE orders >= 2) / SUM(gmv), 2)          AS gmv_from_repeat_pct
FROM delivered;
