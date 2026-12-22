-- 1 и 4. Фиксируем изменение цены и запись аудита одной транзакцией.
BEGIN;
UPDATE products SET price = price + 1 WHERE id = 1;
COMMIT;

SELECT p.id AS product_id, a.old_price, a.new_price, p.price AS committed_price
FROM products p
JOIN product_price_audit a ON a.product_id = p.id
WHERE p.id = 1
ORDER BY a.id DESC
LIMIT 1;

-- Повторяем изменение цены с ошибкой и проверяем откат обеих записей.
BEGIN;
DO $$
DECLARE
    saved_price numeric;
    saved_count bigint;
    violated text;
BEGIN
    SELECT price INTO STRICT saved_price FROM products WHERE id = 1;
    SELECT count(*) INTO saved_count FROM product_price_audit WHERE product_id = 1;
    BEGIN
        UPDATE products SET price = price + 1 WHERE id = 1;
        UPDATE products SET price = 0 WHERE id = 1;
        RAISE EXCEPTION 'Ожидалось нарушение ограничения цены';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS violated = CONSTRAINT_NAME;
        IF violated <> 'ck_products_price' THEN
            RAISE;
        END IF;
    END;
    IF (SELECT price FROM products WHERE id = 1) IS DISTINCT FROM saved_price
       OR (SELECT count(*) FROM product_price_audit WHERE product_id = 1) <> saved_count THEN
        RAISE EXCEPTION 'После ошибки изменились цена или журнал';
    END IF;
    RAISE NOTICE 'После ошибки цена осталась %, число записей аудита осталось %', saved_price, saved_count;
END
$$;
ROLLBACK;

-- Восстанавливаем учебную цену. Обе записи аудита сохраняются.
UPDATE products SET price = price - 1 WHERE id = 1;

-- 2. Показываем заказ внутри транзакции, затем отменяем его.
BEGIN;
CREATE TEMP TABLE demo_order ON COMMIT DROP AS
SELECT place_order(11, ARRAY[1, 2]::bigint[], ARRAY[2, 3]) AS id;

SELECT oi.product_id, oi.quantity, oi.unit_price, s.quantity AS remaining, o.total_amount
FROM demo_order d
JOIN orders o ON o.id = d.id
JOIN order_items oi ON oi.order_id = d.id
JOIN stock s ON s.product_id = oi.product_id
ORDER BY oi.product_id;
ROLLBACK;

SELECT product_id, quantity AS restored_stock
FROM stock
WHERE product_id IN (1, 2)
ORDER BY product_id;

-- 1 и 2. Второй товар недоступен в запрошенном количестве.
-- Обработчик EXCEPTION сам откатывает изменения внутри вложенного блока.
BEGIN;
DO $$
DECLARE
    before_orders bigint;
    before_items bigint;
    before_stock integer;
BEGIN
    SELECT count(*) INTO before_orders FROM orders;
    SELECT count(*) INTO before_items FROM order_items;
    SELECT quantity INTO before_stock FROM stock WHERE product_id = 1;

    BEGIN
        PERFORM place_order(11, ARRAY[1, 2]::bigint[], ARRAY[1, 999999]);
        RAISE EXCEPTION 'Ожидалась ошибка остатка';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Недостаточно товара 2' THEN
            RAISE;
        END IF;
        RAISE NOTICE '%', SQLERRM;
    END;

    IF (SELECT count(*) FROM orders) <> before_orders
        OR (SELECT count(*) FROM order_items) <> before_items
        OR (SELECT quantity FROM stock WHERE product_id = 1) <> before_stock THEN
        RAISE EXCEPTION 'После ошибки изменились заказ, позиции или остаток';
    END IF;
    RAISE NOTICE 'Частичных изменений нет: заказы, позиции и остаток совпадают';
END
$$;
ROLLBACK;

-- 3. Оплаченные позиции продавца за январь, границы в UTC.
SELECT seller_period_revenue(1, '2026-01-01 00:00+00', '2026-02-01 00:00+00') AS revenue;

-- 5. Проверяем три события в одной транзакции.
BEGIN;
INSERT INTO reviews(user_id, product_id, score) VALUES (110, 1200, 5);
SELECT 'INSERT' AS event, rating FROM products WHERE id = 1200;

UPDATE reviews SET score = 3 WHERE user_id = 110 AND product_id = 1200;
SELECT 'UPDATE' AS event, rating FROM products WHERE id = 1200;

DELETE FROM reviews WHERE user_id = 110 AND product_id = 1200;
SELECT 'DELETE' AS event, rating FROM products WHERE id = 1200;
ROLLBACK;
