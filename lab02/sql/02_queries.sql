-- Проверка наполнения
SELECT (SELECT count(*) FROM users) AS users,
       (SELECT count(*) FROM sellers) AS sellers,
       (SELECT count(*) FROM categories) AS categories,
       (SELECT count(*) FROM products) AS products,
       (SELECT count(*) FROM orders) AS orders,
       (SELECT count(*) FROM reviews) AS reviews;

-- Различные цены и названия столбцов
SELECT DISTINCT category_id AS категория, price AS цена
FROM products
ORDER BY 1, 2
LIMIT 10;

-- Несколько условий
SELECT id, title, price
FROM products
WHERE is_active AND (price < 150 OR price > 1050)
ORDER BY id
LIMIT 10;

-- BETWEEN, IN и LIKE
SELECT id, title, price
FROM products
WHERE price BETWEEN 200 AND 500
  AND category_id IN (4, 5)
  AND title LIKE 'Товар 1%'
ORDER BY id
LIMIT 10;

-- Необязательное описание
SELECT id, title
FROM products
WHERE description IS NULL
ORDER BY id
LIMIT 10;

-- Два направления сортировки
SELECT id, category_id, price
FROM products
ORDER BY category_id ASC, price DESC, id
LIMIT 10;

-- Вторая страница, по пять строк
SELECT id, title, price
FROM products
ORDER BY id
LIMIT 5 OFFSET 5;
