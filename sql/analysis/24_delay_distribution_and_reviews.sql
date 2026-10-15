-- Question: How are delivered orders distributed by days early or late against the estimate, and how does each band review?
WITH banded AS (
    SELECT
        CASE
            WHEN delay_days < -20 THEN 1
            WHEN delay_days < -10 THEN 2
            WHEN delay_days < -5  THEN 3
            WHEN delay_days < 0   THEN 4
            WHEN delay_days = 0   THEN 5
            WHEN delay_days <= 3  THEN 6
            WHEN delay_days <= 7  THEN 7
            WHEN delay_days <= 14 THEN 8
            ELSE 9
        END AS band_order,
        review_score
    FROM analytics.fact_orders
    WHERE is_delivered
)
SELECT
    band_order,
    CASE band_order
        WHEN 1 THEN 'More than 20 days early'
        WHEN 2 THEN '11 to 20 days early'
        WHEN 3 THEN '6 to 10 days early'
        WHEN 4 THEN '1 to 5 days early'
        WHEN 5 THEN 'On estimated date'
        WHEN 6 THEN '1 to 3 days late'
        WHEN 7 THEN '4 to 7 days late'
        WHEN 8 THEN '8 to 14 days late'
        ELSE 'More than 14 days late'
    END                                                                   AS delay_band,
    COUNT(*)                                                              AS orders,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)                    AS pct_of_orders,
    ROUND(AVG(review_score), 2)                                           AS avg_review_score,
    ROUND(100.0 * COUNT(*) FILTER (WHERE review_score <= 2) / NULLIF(COUNT(review_score), 0), 2) AS pct_1_or_2_stars
FROM banded
GROUP BY band_order
ORDER BY band_order;
