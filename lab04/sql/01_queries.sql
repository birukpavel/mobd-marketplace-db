-- Сравнение рангов при одинаковых ценах
SELECT id, category_id, price,
       row_number() OVER (PARTITION BY category_id ORDER BY price DESC, id) AS row_no,
       rank() OVER (PARTITION BY category_id ORDER BY price DESC) AS rank,
       dense_rank() OVER (PARTITION BY category_id ORDER BY price DESC) AS dense_rank
FROM products
ORDER BY category_id, price DESC, id
LIMIT 15;

-- Три товара по цене в каждой категории
WITH ranked AS (
    SELECT id, category_id, price,
       row_number() OVER (PARTITION BY category_id ORDER BY price DESC, id) AS rn
    FROM products
)
SELECT *
FROM ranked
WHERE rn <= 3
ORDER BY category_id, rn;

-- Выручка по дням и нарастающий итог, LAG и LEAD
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

-- Доля продавца в выручке категории
WITH amounts AS (
    SELECT p.category_id, p.seller_id, sum(oi.quantity * oi.unit_price) AS revenue
    FROM order_items oi
    JOIN products p ON p.id = oi.product_id
    JOIN orders o ON o.id = oi.order_id
    WHERE o.status = 'paid'
    GROUP BY p.category_id, p.seller_id
)
SELECT *, round(100 * revenue / nullif(
           sum(revenue) OVER (PARTITION BY category_id), 0
       ), 2) AS percent
FROM amounts
ORDER BY category_id, seller_id;

-- Средняя цена: оконная функция сохраняет товары
SELECT id, category_id, price,
       round(avg(price) OVER (PARTITION BY category_id), 2) AS category_avg
FROM products
ORDER BY id
LIMIT 5;

-- Средняя цена: группировка возвращает только категории
SELECT category_id, round(avg(price), 2) AS category_avg
FROM products
GROUP BY category_id
ORDER BY category_id;
