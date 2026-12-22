-- МОБД. ЛР №1. Проверка ограничений целостности в работе.
--
-- Не часть схемы: ничего не создаёт, в конце ROLLBACK. Каждая проверка
-- в своём SAVEPOINT, чтобы ошибка не прерывала остальные.
--
--   psql -d marketplace -f 02_integrity_demo.sql
--
-- Ожидаются 11 ошибок ограничений и одно успешное каскадное удаление.

\set ON_ERROR_STOP off

BEGIN;

-- Подготовка: минимальный связный набор данных.
INSERT INTO users (full_name, email, phone, role) VALUES
    ('Учебный продавец', 'seller@example.com', NULL, 'seller'),
    ('Учебный покупатель', 'buyer@example.com', NULL, 'customer');

INSERT INTO sellers (user_id, store_name, description)
SELECT id, 'ТехноМаркет', 'Магазин электроники'
FROM users WHERE email = 'seller@example.com';

INSERT INTO categories (parent_id, name) VALUES (NULL, 'Электроника');
INSERT INTO categories (parent_id, name)
SELECT id, 'Смартфоны' FROM categories WHERE name = 'Электроника';

INSERT INTO products (seller_id, category_id, title, price)
SELECT s.id, c.id, 'Смартфон Alpha 12', 34990.00
FROM sellers s, categories c
WHERE s.store_name = 'ТехноМаркет' AND c.name = 'Смартфоны';

INSERT INTO stock (product_id, quantity)
SELECT id, 10 FROM products WHERE title = 'Смартфон Alpha 12';

INSERT INTO orders (user_id, status, total_amount)
SELECT id, 'created', 34990.00 FROM users WHERE email = 'buyer@example.com';

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.id, p.id, 1, p.price
FROM orders o, products p
WHERE p.title = 'Смартфон Alpha 12';

\echo ''
\echo 'Подготовка завершена: 2 пользователя, 1 продавец, 2 категории, 1 товар, 1 заказ'
\echo ''

-- 1. Доменная целостность
\echo '1. Цена товара должна быть строго положительной (ck_products_price)'
SAVEPOINT sp;
INSERT INTO products (seller_id, category_id, title, price)
SELECT s.id, c.id, 'Товар с нулевой ценой', 0
FROM sellers s, categories c WHERE c.name = 'Смартфоны';
ROLLBACK TO SAVEPOINT sp;

-- 2. Диапазон оценки
\echo ''
\echo '2. Оценка отзыва допустима только от 1 до 5 (ck_reviews_score)'
SAVEPOINT sp;
INSERT INTO reviews (user_id, product_id, score, comment)
SELECT u.id, p.id, 6, 'Оценка вне диапазона'
FROM users u, products p
WHERE u.email = 'buyer@example.com' AND p.title = 'Смартфон Alpha 12';
ROLLBACK TO SAVEPOINT sp;

-- 3. Нормализация email
\echo ''
\echo '3. Почта хранится в нижнем регистре (ck_users_email)'
SAVEPOINT sp;
INSERT INTO users (full_name, email) VALUES ('Тест Регистра', 'Ivan@Example.COM');
ROLLBACK TO SAVEPOINT sp;

-- 4. Ссылочная целостность
\echo ''
\echo '4. Товар не может ссылаться на несуществующего продавца (fk_products_seller)'
SAVEPOINT sp;
INSERT INTO products (seller_id, category_id, title, price)
SELECT 999999, c.id, 'Товар призрачного магазина', 100.00
FROM categories c WHERE c.name = 'Смартфоны';
ROLLBACK TO SAVEPOINT sp;

-- 5. Сущностная целостность
\echo ''
\echo '5. У пользователя не может быть двух магазинов (uq_sellers_user)'
SAVEPOINT sp;
INSERT INTO sellers (user_id, store_name)
SELECT id, 'Второй магазин того же владельца'
FROM users WHERE email = 'seller@example.com';
ROLLBACK TO SAVEPOINT sp;

-- 6. Один отзыв на товар
\echo ''
\echo '6. Повторный отзыв на тот же товар запрещён (uq_reviews_user_product)'
SAVEPOINT sp;
INSERT INTO reviews (user_id, product_id, score)
SELECT u.id, p.id, 5 FROM users u, products p
WHERE u.email = 'buyer@example.com' AND p.title = 'Смартфон Alpha 12';
INSERT INTO reviews (user_id, product_id, score)
SELECT u.id, p.id, 4 FROM users u, products p
WHERE u.email = 'buyer@example.com' AND p.title = 'Смартфон Alpha 12';
ROLLBACK TO SAVEPOINT sp;

-- 7. Связь статуса и даты оплаты
\echo ''
\echo '7. Дата оплаты не может стоять у неоплаченного платежа (ck_payments_paid_at)'
SAVEPOINT sp;
INSERT INTO payments (order_id, amount, status, paid_at)
SELECT id, 34990.00, 'pending', now() FROM orders LIMIT 1;
ROLLBACK TO SAVEPOINT sp;

-- 8. Иерархия: петля на себя
\echo ''
\echo '8. Категория не может ссылаться сама на себя (ck_categories_parent)'
SAVEPOINT sp;
UPDATE categories SET parent_id = id WHERE name = 'Смартфоны';
ROLLBACK TO SAVEPOINT sp;

-- 9. RESTRICT: продавец с товарами
\echo ''
\echo '9. Нельзя удалить продавца, у которого есть товары (fk_products_seller)'
SAVEPOINT sp;
DELETE FROM sellers WHERE store_name = 'ТехноМаркет';
ROLLBACK TO SAVEPOINT sp;

-- 10. RESTRICT: товар в заказе
\echo ''
\echo '10. Нельзя удалить товар, входящий в заказ (fk_order_items_product)'
SAVEPOINT sp;
DELETE FROM products WHERE title = 'Смартфон Alpha 12';
ROLLBACK TO SAVEPOINT sp;

-- 11. RESTRICT: родительская категория
\echo ''
\echo '11. Нельзя удалить категорию с подкатегориями (fk_categories_parent)'
SAVEPOINT sp;
DELETE FROM categories WHERE name = 'Электроника';
ROLLBACK TO SAVEPOINT sp;

-- 12. CASCADE: ошибки быть не должно, смотрим счётчик до и после.
\echo ''
\echo '12. Удаление заказа каскадно удаляет его позиции (fk_order_items_order)'
SAVEPOINT sp;
SELECT count(*) AS positions_before FROM order_items;
DELETE FROM orders;
SELECT count(*) AS positions_after FROM order_items;
ROLLBACK TO SAVEPOINT sp;

-- Откат.
ROLLBACK;

\echo ''
\echo 'Число строк после отката'
SELECT
    (SELECT count(*) FROM users)       AS users,
    (SELECT count(*) FROM sellers)     AS sellers,
    (SELECT count(*) FROM categories)  AS categories,
    (SELECT count(*) FROM products)    AS products,
    (SELECT count(*) FROM orders)      AS orders,
    (SELECT count(*) FROM order_items) AS order_items;
