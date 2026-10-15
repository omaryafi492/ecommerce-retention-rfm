-- Question: Which product categories generate the most revenue within each RFM segment?
WITH segment_category AS (
    SELECT
        r.segment_order,
        r.segment,
        p.category_name,
        COUNT(DISTINCT i.order_id) AS orders,
        SUM(i.price)               AS revenue
    FROM analytics.customer_rfm r
    JOIN analytics.fact_orders o      ON o.customer_unique_id = r.customer_unique_id AND o.is_delivered
    JOIN analytics.fact_order_items i ON i.order_id = o.order_id
    JOIN analytics.dim_product p      ON p.product_id = i.product_id
    GROUP BY r.segment_order, r.segment, p.category_name
),
ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (PARTITION BY segment ORDER BY revenue DESC, category_name) AS category_rank,
        100.0 * revenue / SUM(revenue) OVER (PARTITION BY segment)                    AS pct_of_segment_revenue
    FROM segment_category
)
SELECT
    segment_order,
    segment,
    category_rank,
    category_name,
    orders,
    ROUND(revenue, 2)                AS revenue,
    ROUND(pct_of_segment_revenue, 2) AS pct_of_segment_revenue
FROM ranked
WHERE category_rank <= 5
ORDER BY segment_order, category_rank;
