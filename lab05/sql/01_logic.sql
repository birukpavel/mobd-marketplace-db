BEGIN;

ALTER TABLE products ADD COLUMN IF NOT EXISTS rating numeric(3,2);

COMMENT ON COLUMN products.rating IS 'Средняя оценка из отзывов; NULL при их отсутствии';

CREATE TABLE IF NOT EXISTS product_price_audit (
    id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    product_id bigint NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    old_price numeric(12,2) NOT NULL,
    new_price numeric(12,2) NOT NULL,
    changed_at timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE product_price_audit IS 'История изменения цен товаров';
COMMENT ON COLUMN product_price_audit.id IS 'Идентификатор записи журнала';
COMMENT ON COLUMN product_price_audit.product_id IS 'Товар, цена которого изменилась';
COMMENT ON COLUMN product_price_audit.old_price IS 'Цена до изменения';
COMMENT ON COLUMN product_price_audit.new_price IS 'Цена после изменения';
COMMENT ON COLUMN product_price_audit.changed_at IS 'Время изменения цены';

CREATE OR REPLACE FUNCTION audit_product_price()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.price IS DISTINCT FROM OLD.price THEN
        INSERT INTO product_price_audit(product_id, old_price, new_price)
        VALUES (NEW.id, OLD.price, NEW.price);
    END IF;
    RETURN NEW;
END
$$;

DROP TRIGGER IF EXISTS trg_product_price ON products;
CREATE TRIGGER trg_product_price
AFTER UPDATE OF price ON products
FOR EACH ROW EXECUTE FUNCTION audit_product_price();

CREATE OR REPLACE FUNCTION refresh_product_rating()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP <> 'INSERT' THEN
        UPDATE products
        SET rating = (
            SELECT round(avg(score), 2)
            FROM reviews
            WHERE product_id = OLD.product_id
        )
        WHERE id = OLD.product_id;
    END IF;
    IF TG_OP <> 'DELETE' THEN
        UPDATE products
        SET rating = (
            SELECT round(avg(score), 2)
            FROM reviews
            WHERE product_id = NEW.product_id
        )
        WHERE id = NEW.product_id;
    END IF;
    RETURN NULL;
END
$$;

DROP TRIGGER IF EXISTS trg_review_rating ON reviews;
CREATE TRIGGER trg_review_rating
AFTER INSERT OR UPDATE OR DELETE ON reviews
FOR EACH ROW EXECUTE FUNCTION refresh_product_rating();

UPDATE products p
SET rating = (
    SELECT round(avg(score), 2) FROM reviews WHERE product_id = p.id
);

CREATE OR REPLACE FUNCTION refresh_order_total()
RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    IF TG_OP <> 'INSERT' THEN
        UPDATE orders
        SET total_amount = (
            SELECT coalesce(sum(quantity * unit_price), 0)
            FROM order_items
            WHERE order_id = OLD.order_id
        )
        WHERE id = OLD.order_id;
    END IF;
    IF TG_OP <> 'DELETE' THEN
        UPDATE orders
        SET total_amount = (
            SELECT coalesce(sum(quantity * unit_price), 0)
            FROM order_items
            WHERE order_id = NEW.order_id
        )
        WHERE id = NEW.order_id;
    END IF;
    RETURN NULL;
END
$$;

DROP TRIGGER IF EXISTS trg_order_total ON order_items;
CREATE TRIGGER trg_order_total
AFTER INSERT OR UPDATE OR DELETE ON order_items
FOR EACH ROW EXECUTE FUNCTION refresh_order_total();

CREATE OR REPLACE FUNCTION seller_period_revenue(
    p_seller bigint, p_from timestamptz, p_to timestamptz
)
RETURNS numeric LANGUAGE plpgsql STABLE AS $$
DECLARE
    result numeric;
BEGIN
    SELECT coalesce(sum(oi.quantity * oi.unit_price), 0)
    INTO result
    FROM order_items oi
    JOIN orders o ON o.id = oi.order_id
    JOIN products p ON p.id = oi.product_id
    WHERE p.seller_id = p_seller
      AND o.status = 'paid'
      AND o.created_at >= p_from
      AND o.created_at < p_to;

    RETURN result;
END
$$;

CREATE OR REPLACE FUNCTION place_order(
    p_user bigint, p_products bigint[], p_quantities integer[]
)
RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE
    new_order bigint;
    item record;
    available integer;
    current_price numeric(12,2);
BEGIN
    IF coalesce(cardinality(p_products), 0) = 0
       OR cardinality(p_products) IS DISTINCT FROM cardinality(p_quantities)
       OR array_position(p_products, NULL) IS NOT NULL
       OR array_position(p_quantities, NULL) IS NOT NULL
       OR EXISTS (SELECT 1 FROM unnest(p_quantities) q WHERE q <= 0)
       OR (SELECT count(DISTINCT x) FROM unnest(p_products) x) <> cardinality(p_products) THEN
        RAISE EXCEPTION 'Некорректный список товаров или количеств';
    END IF;

    INSERT INTO orders(user_id) VALUES (p_user) RETURNING id INTO new_order;

    FOR item IN
        SELECT x.product_id, x.qty
        FROM unnest(p_products, p_quantities) AS x(product_id, qty)
        ORDER BY x.product_id
    LOOP
        SELECT s.quantity, p.price
        INTO available, current_price
        FROM stock s
        JOIN products p ON p.id = s.product_id
        WHERE s.product_id = item.product_id AND p.is_active
        FOR UPDATE OF s;

        IF NOT FOUND OR available < item.qty THEN
            RAISE EXCEPTION 'Недостаточно товара %', item.product_id;
        END IF;

        UPDATE stock
        SET quantity = quantity - item.qty, updated_at = now()
        WHERE product_id = item.product_id;

        INSERT INTO order_items(order_id, product_id, quantity, unit_price)
        VALUES (new_order, item.product_id, item.qty, current_price);
    END LOOP;

    RETURN new_order;
END
$$;

COMMIT;
