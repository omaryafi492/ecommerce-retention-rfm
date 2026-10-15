-- Question: How long do repeat customers take to place their second delivered order?
WITH ordered AS (
    SELECT
        customer_unique_id,
        purchase_date,
        ROW_NUMBER() OVER (PARTITION BY customer_unique_id ORDER BY purchase_ts, order_id) AS order_number,
        LAG(purchase_date) OVER (PARTITION BY customer_unique_id ORDER BY purchase_ts, order_id) AS prev_purchase_date
    FROM analytics.fact_orders
    WHERE is_delivered
),
second_orders AS (
    SELECT customer_unique_id, purchase_date - prev_purchase_date AS days_to_second
    FROM ordered
    WHERE order_number = 2
),
bucketed AS (
    SELECT
        CASE
            WHEN days_to_second = 0    THEN 1
            WHEN days_to_second <= 7   THEN 2
            WHEN days_to_second <= 30  THEN 3
            WHEN days_to_second <= 90  THEN 4
            WHEN days_to_second <= 180 THEN 5
            WHEN days_to_second <= 365 THEN 6
            ELSE 7
        END AS bucket_order,
        days_to_second
    FROM second_orders
)
SELECT
    bucket_order,
    CASE bucket_order
        WHEN 1 THEN 'Same day'
        WHEN 2 THEN '1 to 7 days'
        WHEN 3 THEN '8 to 30 days'
        WHEN 4 THEN '31 to 90 days'
        WHEN 5 THEN '91 to 180 days'
        WHEN 6 THEN '181 to 365 days'
        ELSE 'Over 365 days'
    END                                                       AS days_to_second_order,
    COUNT(*)                                                  AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)        AS pct_of_repeat_customers,
    ROUND(100.0 * SUM(COUNT(*)) OVER (ORDER BY bucket_order)
          / SUM(COUNT(*)) OVER (), 2)                         AS cumulative_pct
FROM bucketed
GROUP BY bucket_order
ORDER BY bucket_order;
