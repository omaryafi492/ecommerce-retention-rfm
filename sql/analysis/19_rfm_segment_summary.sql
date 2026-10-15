-- Question: How large is each RFM segment, how does it behave, and how much revenue does it represent?
SELECT
    segment_order,
    segment,
    COUNT(*)                                                     AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)           AS pct_of_customers,
    ROUND(AVG(recency_days), 0)                                  AS avg_recency_days,
    ROUND(AVG(frequency), 2)                                     AS avg_orders,
    ROUND(AVG(monetary), 2)                                      AS avg_monetary,
    ROUND(SUM(monetary), 2)                                      AS total_monetary,
    ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 2) AS pct_of_revenue
FROM analytics.customer_rfm
GROUP BY segment_order, segment
ORDER BY segment_order;
