-- Question: How did January to August 2018 compare with January to August 2017?
WITH period_totals AS (
    SELECT
        EXTRACT(YEAR FROM purchase_date)::INT AS year,
        COUNT(*)                              AS delivered_orders,
        SUM(order_value)                      AS gmv,
        COUNT(DISTINCT customer_unique_id)    AS active_customers,
        AVG(delivery_days)                    AS avg_delivery_days,
        AVG(delivered_late::INT)              AS late_rate
    FROM analytics.fact_orders
    WHERE is_delivered
      AND EXTRACT(MONTH FROM purchase_date) BETWEEN 1 AND 8
      AND EXTRACT(YEAR FROM purchase_date) IN (2017, 2018)
    GROUP BY 1
)
SELECT
    year,
    delivered_orders,
    ROUND(gmv, 2)                                                      AS gmv,
    ROUND(gmv / delivered_orders, 2)                                   AS aov,
    active_customers,
    ROUND(avg_delivery_days, 2)                                        AS avg_delivery_days,
    ROUND(100 * late_rate, 2)                                          AS late_rate_pct,
    ROUND(100.0 * (gmv - LAG(gmv) OVER (ORDER BY year)) / LAG(gmv) OVER (ORDER BY year), 2) AS gmv_growth_pct,
    ROUND(100.0 * (delivered_orders - LAG(delivered_orders) OVER (ORDER BY year))
          / LAG(delivered_orders) OVER (ORDER BY year), 2)             AS orders_growth_pct
FROM period_totals
ORDER BY year;
