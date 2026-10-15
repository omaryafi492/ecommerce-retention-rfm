-- Question: On which weekdays and at what hours do customers place their orders?
SELECT
    d.day_of_week,
    d.day_name,
    EXTRACT(HOUR FROM o.purchase_ts)::INT AS purchase_hour,
    COUNT(*)                              AS orders
FROM analytics.fact_orders o
JOIN analytics.dim_date d ON d.date_key = o.purchase_date
GROUP BY d.day_of_week, d.day_name, EXTRACT(HOUR FROM o.purchase_ts)
ORDER BY d.day_of_week, purchase_hour;
