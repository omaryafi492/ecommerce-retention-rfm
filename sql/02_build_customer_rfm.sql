-- Build analytics.customer_rfm: Recency, Frequency and Monetary scores and one
-- of six segments for every customer with at least one delivered order.
--
-- Scoring scheme (97% of customers have exactly one delivered order, so a
-- quintile on frequency would be meaningless):
--   snapshot_date = day after the last delivered-order purchase date in the data
--   recency_days  = snapshot_date minus the customer's last delivered purchase date
--   frequency     = number of delivered orders
--   monetary      = sum of item price plus freight over delivered orders (BRL)
--   r_score       = NTILE(5) on recency, 5 = most recent
--   m_score       = NTILE(5) on monetary, 5 = highest spend
--   f_score       = 1 for one order, 2 for two or more orders
--
-- Segments (every customer falls into exactly one):
--   Loyal Repeat Buyers     f_score = 2 and r_score 3 to 5
--   At-Risk Repeat Buyers   f_score = 2 and r_score 1 to 2
--   Recent High Spenders    f_score = 1, r_score 4 to 5, m_score 4 to 5
--   Recent Low Spenders     f_score = 1, r_score 4 to 5, m_score 1 to 3
--   Lapsed High Spenders    f_score = 1, r_score 1 to 3, m_score 4 to 5
--   Lapsed Low Spenders     f_score = 1, r_score 1 to 3, m_score 1 to 3

SET client_min_messages = warning;

DROP TABLE IF EXISTS analytics.customer_rfm;

CREATE TABLE analytics.customer_rfm AS
WITH snapshot AS (
    SELECT MAX(purchase_date) + 1 AS snapshot_date
    FROM analytics.fact_orders
    WHERE is_delivered
),
customer_values AS (
    SELECT
        o.customer_unique_id,
        MIN(o.purchase_date)      AS first_purchase_date,
        MAX(o.purchase_date)      AS last_purchase_date,
        COUNT(*)                  AS frequency,
        SUM(o.order_value)        AS monetary
    FROM analytics.fact_orders o
    WHERE o.is_delivered
    GROUP BY o.customer_unique_id
),
scored AS (
    SELECT
        cv.customer_unique_id,
        s.snapshot_date,
        cv.first_purchase_date,
        cv.last_purchase_date,
        s.snapshot_date - cv.last_purchase_date AS recency_days,
        cv.frequency,
        cv.monetary,
        NTILE(5) OVER (ORDER BY s.snapshot_date - cv.last_purchase_date DESC, cv.customer_unique_id) AS r_score,
        CASE WHEN cv.frequency >= 2 THEN 2 ELSE 1 END                                                AS f_score,
        NTILE(5) OVER (ORDER BY cv.monetary, cv.customer_unique_id)                                  AS m_score
    FROM customer_values cv
    CROSS JOIN snapshot s
)
SELECT
    customer_unique_id,
    snapshot_date,
    first_purchase_date,
    last_purchase_date,
    recency_days,
    frequency,
    monetary,
    r_score,
    f_score,
    m_score,
    CONCAT(r_score, f_score, m_score) AS rfm_code,
    CASE
        WHEN f_score = 2 AND r_score >= 3 THEN 'Loyal Repeat Buyers'
        WHEN f_score = 2                  THEN 'At-Risk Repeat Buyers'
        WHEN r_score >= 4 AND m_score >= 4 THEN 'Recent High Spenders'
        WHEN r_score >= 4                  THEN 'Recent Low Spenders'
        WHEN m_score >= 4                  THEN 'Lapsed High Spenders'
        ELSE                                    'Lapsed Low Spenders'
    END AS segment,
    CASE
        WHEN f_score = 2 AND r_score >= 3 THEN 1
        WHEN f_score = 2                  THEN 2
        WHEN r_score >= 4 AND m_score >= 4 THEN 3
        WHEN r_score >= 4                  THEN 4
        WHEN m_score >= 4                  THEN 5
        ELSE                                    6
    END AS segment_order
FROM scored;

ALTER TABLE analytics.customer_rfm ADD PRIMARY KEY (customer_unique_id);
ALTER TABLE analytics.customer_rfm
    ADD CONSTRAINT fk_rfm_customer FOREIGN KEY (customer_unique_id)
        REFERENCES analytics.dim_customer (customer_unique_id);
CREATE INDEX ix_customer_rfm_segment ON analytics.customer_rfm (segment);

ANALYZE analytics.customer_rfm;
