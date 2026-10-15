-- Question: How are single-order customers spread across recency and monetary scores?
SELECT
    r_score,
    m_score,
    COUNT(*)                                            AS customers,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct_of_single_order_customers,
    ROUND(AVG(monetary), 2)                             AS avg_monetary
FROM analytics.customer_rfm
WHERE f_score = 1
GROUP BY r_score, m_score
ORDER BY r_score DESC, m_score DESC;
