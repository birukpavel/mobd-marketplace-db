-- ЛР №7. Сверка итоговой базы после DDL, наполнения и скрипта ЛР №6.

SELECT count(*) FILTER (WHERE table_type = 'BASE TABLE') AS tables,
       count(*) FILTER (WHERE table_type = 'VIEW') AS views
FROM information_schema.tables
WHERE table_schema = 'public';

SELECT (SELECT count(*) FROM products) AS products,
       (SELECT count(*) FROM orders) AS orders,
       (SELECT count(*) FROM reviews) AS reviews,
       (SELECT count(*) FROM products WHERE attributes <> '{}'::jsonb) AS with_attributes;

SELECT 'order_total' AS check_name, count(*) AS mismatches
FROM orders AS o
WHERE o.total_amount IS DISTINCT FROM (
    SELECT coalesce(sum(oi.quantity * oi.unit_price), 0)
    FROM order_items AS oi WHERE oi.order_id = o.id
)
UNION ALL
SELECT 'product_rating', count(*)
FROM products AS p
WHERE p.rating IS DISTINCT FROM (
    SELECT round(avg(r.score), 2)
    FROM reviews AS r WHERE r.product_id = p.id
);

SELECT s.store_name, s.revenue,
       dense_rank() OVER (ORDER BY s.revenue DESC) AS revenue_rank
FROM seller_revenue AS s
ORDER BY revenue_rank, s.id
LIMIT 5;

SELECT c.name, c.product_count, c.avg_price
FROM category_summary AS c
ORDER BY c.product_count DESC, c.id;

SELECT indexname, split_part(indexdef, ' USING ', 2) AS method_and_keys
FROM pg_indexes
WHERE schemaname = 'public'
  AND indexname IN ('idx_products_price', 'idx_orders_created_at', 'idx_products_attributes')
ORDER BY indexname;
