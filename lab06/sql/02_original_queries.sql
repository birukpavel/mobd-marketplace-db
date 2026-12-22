-- Выполнить после 01_indexes.sql в учебной базе.
-- Сравнение исходных запросов ЛР №2 и №4 без изменения фильтров.
BEGIN;
DROP INDEX idx_products_price;
DROP INDEX idx_orders_created_at;
ANALYZE products;
ANALYZE orders;

-- До создания B-tree.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, price
FROM products
WHERE price BETWEEN 200 AND 500
  AND category_id IN (4, 5)
  AND title LIKE 'Товар 1%'
ORDER BY id
LIMIT 10;

EXPLAIN (ANALYZE, BUFFERS)
WITH daily AS (
    SELECT (created_at AT TIME ZONE 'UTC')::date AS day, sum(total_amount) AS revenue
    FROM orders
    WHERE status = 'paid'
    GROUP BY 1
)
SELECT day, revenue,
       sum(revenue) OVER (
           ORDER BY day ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_total,
       lag(revenue) OVER (ORDER BY day) AS previous,
       lead(revenue) OVER (ORDER BY day) AS next,
       revenue - lag(revenue) OVER (ORDER BY day) AS change
FROM daily
ORDER BY day;

CREATE INDEX idx_products_price ON products(price);
CREATE INDEX idx_orders_created_at ON orders(created_at);

-- После создания B-tree.
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title, price
FROM products
WHERE price BETWEEN 200 AND 500
  AND category_id IN (4, 5)
  AND title LIKE 'Товар 1%'
ORDER BY id
LIMIT 10;

EXPLAIN (ANALYZE, BUFFERS)
WITH daily AS (
    SELECT (created_at AT TIME ZONE 'UTC')::date AS day, sum(total_amount) AS revenue
    FROM orders
    WHERE status = 'paid'
    GROUP BY 1
)
SELECT day, revenue,
       sum(revenue) OVER (
           ORDER BY day ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_total,
       lag(revenue) OVER (ORDER BY day) AS previous,
       lead(revenue) OVER (ORDER BY day) AS next,
       revenue - lag(revenue) OVER (ORDER BY day) AS change
FROM daily
ORDER BY day;

-- Возвращаем индексы к исходному состоянию.
ROLLBACK;
