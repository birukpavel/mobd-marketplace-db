-- Данные предназначены для чистой схемы из лабораторной работы №1.
-- Повторный запуск скрипта наполнения пересоздаёт данные.
BEGIN;

DO $$
BEGIN
    IF to_regclass('product_price_audit') IS NULL THEN
        TRUNCATE deliveries, payments, order_items, orders, reviews, cart_items,
                 carts, stock, products, categories, addresses, sellers, users RESTART IDENTITY;
    ELSE
        TRUNCATE product_price_audit, deliveries, payments, order_items, orders, reviews,
                 cart_items, carts, stock, products, categories, addresses, sellers, users RESTART IDENTITY;
    END IF;
END
$$;

INSERT INTO users (full_name, email, role)
SELECT 'Пользователь ' || n, 'user' || n || '@example.com',
       CASE WHEN n <= 10 THEN 'seller' ELSE 'customer' END
FROM generate_series(1, 110) AS n ORDER BY n::integer;

INSERT INTO sellers (user_id, store_name)
SELECT n, 'Магазин ' || n FROM generate_series(1, 10) AS n ORDER BY n;

INSERT INTO categories (name) VALUES ('Электроника'), ('Дом'), ('Книги');

INSERT INTO categories (name, parent_id) VALUES
    ('Телефоны', 1), ('Аксессуары', 1), ('Посуда', 2), ('Литература', 3);

INSERT INTO addresses (user_id, city, street, house, apartment)
SELECT n, CASE WHEN n % 2 = 0 THEN 'Москва' ELSE 'Казань' END,
       'Учебная', n::text, CASE WHEN n % 3 = 0 THEN NULL ELSE n::text END
FROM generate_series(1, 110) AS n ORDER BY n::integer;

INSERT INTO products (seller_id, category_id, title, description, price)
SELECT 1 + (n - 1) % 10, 4 + (n - 1) % 4, 'Товар ' || n,
       CASE WHEN n % 4 = 0 THEN NULL ELSE 'Описание ' || n END,
       (100 + (n % 100) * 10)::numeric
FROM generate_series(1, 1200) AS n ORDER BY n;

INSERT INTO stock (product_id, quantity)
SELECT id, 10 + id % 50 FROM products;

INSERT INTO carts (user_id) SELECT id FROM users ORDER BY id;

INSERT INTO cart_items (cart_id, product_id, quantity)
SELECT id, id, 1 FROM carts;

INSERT INTO orders (user_id, status, total_amount, created_at)
SELECT 11 + (n - 1) % 100, 'paid', 100 + (n % 100) * 10,
       TIMESTAMPTZ '2026-01-01 12:00:00+00' + (n % 30) * INTERVAL '1 day'
FROM generate_series(1, 1200) AS n ORDER BY n;

INSERT INTO order_items (order_id, product_id, quantity, unit_price)
SELECT o.id, p.id, 1, p.price FROM orders o JOIN products p ON p.id = o.id;

INSERT INTO payments (order_id, amount, status, paid_at)
SELECT id, total_amount, 'succeeded', created_at FROM orders;

INSERT INTO deliveries (order_id, address_id)
SELECT id, user_id FROM orders;

INSERT INTO reviews (user_id, product_id, score, comment)
SELECT o.user_id, o.id, 1 + (o.id % 5)::integer, 'Учебный отзыв'
FROM orders o WHERE o.id <= 600;

COMMIT;
ANALYZE;
