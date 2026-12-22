-- Товары, категории и продавцы
SELECT p.id, p.title, c.name AS category, s.store_name
FROM products p
JOIN categories c ON c.id = p.category_id
JOIN sellers s ON s.id = p.seller_id
ORDER BY p.id
LIMIT 5;

-- Товары без отзывов
SELECT p.id, p.title
FROM products p
LEFT JOIN reviews r ON r.product_id = p.id
WHERE r.id IS NULL
ORDER BY p.id
LIMIT 5;

-- Количество и средняя цена по категории
SELECT c.name, count(p.id), round(avg(p.price), 2)
FROM categories c
LEFT JOIN products p ON p.category_id = c.id
GROUP BY c.id
ORDER BY c.id;

-- Продавцы с выручкой более 60000
SELECT s.store_name, sum(oi.quantity * oi.unit_price) AS revenue
FROM sellers s
JOIN products p ON p.seller_id = s.id
JOIN order_items oi ON oi.product_id = p.id
JOIN orders o ON o.id = oi.order_id
WHERE o.status = 'paid'
GROUP BY s.id
HAVING sum(oi.quantity * oi.unit_price) > 60000
ORDER BY s.id;

-- Скалярный подзапрос
SELECT id, title, price
FROM products
WHERE price > (SELECT avg(price) FROM products)
ORDER BY id
LIMIT 5;

-- Подзапрос IN
SELECT id, title
FROM products
WHERE category_id IN (
    SELECT id FROM categories WHERE parent_id = 1
)
ORDER BY id
LIMIT 5;

-- Подзапрос EXISTS
SELECT id, title
FROM products p
WHERE EXISTS (
    SELECT 1 FROM reviews r WHERE r.product_id = p.id
)
ORDER BY id
LIMIT 5;

-- CTE: оборот категорий
WITH lines AS (
    SELECT p.category_id, oi.quantity * oi.unit_price AS amount
    FROM order_items oi
    JOIN products p ON p.id = oi.product_id
    JOIN orders o ON o.id = oi.order_id
    WHERE o.status = 'paid'
)
SELECT c.name, sum(lines.amount)
FROM lines
JOIN categories c ON c.id = lines.category_id
GROUP BY c.id
ORDER BY c.id;

-- Рекурсивный обход, с защитой от цикла
WITH RECURSIVE tree AS (
    SELECT id, parent_id, name, ARRAY[id] AS path, 0 AS depth
    FROM categories
    WHERE parent_id IS NULL
    UNION ALL
    SELECT c.id, c.parent_id, c.name, t.path || c.id, t.depth + 1
    FROM categories c
    JOIN tree t ON c.parent_id = t.id
    WHERE NOT c.id = ANY(t.path)
)
SELECT id, name, depth
FROM tree
ORDER BY path;

-- Аналитические представления
CREATE OR REPLACE VIEW category_summary AS
SELECT c.id, c.name, count(p.id) AS product_count,
       round(avg(p.price), 2) AS avg_price
FROM categories c
LEFT JOIN products p ON p.category_id = c.id
GROUP BY c.id;

CREATE OR REPLACE VIEW seller_revenue AS
SELECT s.id, s.store_name,
       coalesce(sum(oi.quantity * oi.unit_price)
                FILTER (WHERE o.status = 'paid'), 0) AS revenue
FROM sellers s
LEFT JOIN products p ON p.seller_id = s.id
LEFT JOIN order_items oi ON oi.product_id = p.id
LEFT JOIN orders o ON o.id = oi.order_id
GROUP BY s.id;

SELECT *
FROM category_summary
ORDER BY id;

SELECT *
FROM seller_revenue
ORDER BY id;
