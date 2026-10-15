-- Question: What recency, frequency and spend ranges does each RFM score cover?
SELECT 'Recency (days)' AS dimension, r_score AS score, COUNT(*) AS customers,
       MIN(recency_days)::NUMERIC AS min_value, MAX(recency_days)::NUMERIC AS max_value,
       ROUND(AVG(recency_days), 1) AS avg_value
FROM analytics.customer_rfm GROUP BY r_score
UNION ALL
SELECT 'Frequency (orders)', f_score, COUNT(*), MIN(frequency), MAX(frequency), ROUND(AVG(frequency), 2)
FROM analytics.customer_rfm GROUP BY f_score
UNION ALL
SELECT 'Monetary (BRL)', m_score, COUNT(*), MIN(monetary), MAX(monetary), ROUND(AVG(monetary), 2)
FROM analytics.customer_rfm GROUP BY m_score
ORDER BY dimension, score;
