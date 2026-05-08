
SELECT
    -- this is orderdetails
    o.order_id,
    o.order_date,
    o.delivery_date,
    o.status,
    o.is_returned,
    o.quantity,
    o.unit_price,
    o.discount_pct,
    o.total_amount,
    o.shipping_cost,
    o.payment_method,

    -- Customer detai
    c.customer_id,
    c.first_name,
    c.last_name,
    c.email           AS customer_email,
    c.city            AS customer_city,
    c.country         AS customer_country,
    c.segment         AS customer_segment,

    -- Product detail
    p.product_id,
    p.product_name,
    p.category        AS product_category,
    p.price           AS listed_price,
    p.cost            AS product_cost,

    -- Seller detail
    s.seller_id,
    s.store_name,
    s.owner_name,
    s.country         AS seller_country,
    s.category        AS seller_category,
    s.commission_rate,

    -- Review details
    r.review_id,
    r.rating          AS review_rating,
    r.review_title,
    r.review_date,
    r.is_verified,
    r.helpful_votes

FROM ecommerce.orders o
LEFT JOIN ecommerce.customers c  ON o.customer_id = c.customer_id
LEFT JOIN ecommerce.products  p  ON o.product_id  = p.product_id
LEFT JOIN ecommerce.sellers   s  ON o.seller_id   = s.seller_id
LEFT JOIN ecommerce.reviews   r  ON o.order_id    = r.order_id;



SELECT
    s.seller_id,
    s.store_name,
    s.country                                   AS seller_country,
    COUNT(o.order_id)                           AS total_orders,
    ROUND(SUM(o.total_amount)::numeric, 2)      AS total_revenue,
    ROUND(AVG(o.total_amount)::numeric, 2)      AS avg_order_value
FROM ecommerce.orders o
JOIN ecommerce.sellers s ON o.seller_id = s.seller_id
GROUP BY s.seller_id, s.store_name, s.country
ORDER BY total_revenue DESC;



SELECT
    p.category,
    COUNT(o.order_id)                                           AS total_orders,
    COUNT(CASE WHEN o.is_returned = TRUE THEN 1 END)           AS returned_orders,
    ROUND(
        COUNT(CASE WHEN o.is_returned = TRUE THEN 1 END) * 100.0
        / NULLIF(COUNT(o.order_id), 0), 2
    )                                                           AS return_rate_pct
FROM ecommerce.orders o
JOIN ecommerce.products p ON o.product_id = p.product_id
GROUP BY p.category
ORDER BY return_rate_pct DESC;



SELECT
    s.seller_id,
    s.store_name,
    ROUND(AVG(r.rating)::numeric, 2)            AS avg_review_rating,
    COUNT(r.review_id)                          AS total_reviews
FROM ecommerce.sellers s
JOIN ecommerce.orders  o ON s.seller_id = o.seller_id
JOIN ecommerce.reviews r ON o.order_id  = r.order_id
GROUP BY s.seller_id, s.store_name
ORDER BY avg_review_rating DESC;



WITH order_summary AS (
    SELECT
        o.order_id,
        o.total_amount,
        o.status,
        o.is_returned,
        c.first_name || ' ' || c.last_name      AS customer_name,
        c.segment                               AS customer_segment,
        p.category                              AS product_category,
        s.store_name                            AS seller_name,
        r.rating                                AS review_rating
    FROM ecommerce.orders o
    LEFT JOIN ecommerce.customers c ON o.customer_id = c.customer_id
    LEFT JOIN ecommerce.products  p ON o.product_id  = p.product_id
    LEFT JOIN ecommerce.sellers   s ON o.seller_id   = s.seller_id
    LEFT JOIN ecommerce.reviews   r ON o.order_id    = r.order_id
),
avg_order AS (
    SELECT AVG(total_amount) AS avg_amount FROM order_summary
)
SELECT
    os.*,
    ROUND(ao.avg_amount::numeric, 2)            AS overall_avg_order_value
FROM order_summary os
CROSS JOIN avg_order ao
WHERE os.total_amount > ao.avg_amount
ORDER BY os.total_amount DESC;



SELECT
    c.customer_id,
    c.first_name || ' ' || c.last_name          AS customer_name,
    c.segment,
    c.country,
    SUM(o.total_amount)                         AS total_spend,
    COUNT(o.order_id)                           AS total_orders,
    ROUND(AVG(o.total_amount)::numeric, 2)      AS avg_order_value,
    RANK() OVER (
        ORDER BY SUM(o.total_amount) DESC
    )                                           AS spend_rank,
    RANK() OVER (
        PARTITION BY c.segment
        ORDER BY SUM(o.total_amount) DESC
    )                                           AS spend_rank_within_segment
FROM ecommerce.customers c
JOIN ecommerce.orders o ON c.customer_id = o.customer_id
GROUP BY c.customer_id, c.first_name, c.last_name, c.segment, c.country
ORDER BY total_spend DESC;