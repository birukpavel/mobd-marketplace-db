-- ЛР №6. Запускать после наполнения учебной базы из ЛР №2.
BEGIN;
SET LOCAL TIME ZONE 'UTC';

-- 1. Общий цвет и разные свойства в каждой товарной категории.
ALTER TABLE products ADD COLUMN IF NOT EXISTS attributes jsonb NOT NULL DEFAULT '{}'::jsonb;
COMMENT ON COLUMN products.attributes IS 'Характеристики товара в формате JSONB';

WITH new_attributes AS (
    SELECT id,
           jsonb_build_object('color', CASE WHEN id % 100 = 0 THEN 'red' ELSE 'blue' END)
           || CASE category_id
                WHEN 4 THEN jsonb_build_object('storage_gb', 128)
                WHEN 5 THEN jsonb_build_object('connector', 'USB-C')
                WHEN 6 THEN jsonb_build_object('material', 'ceramic')
                WHEN 7 THEN jsonb_build_object('language', 'ru')
                ELSE '{}'::jsonb
              END AS attributes
    FROM products
)
UPDATE products AS p
SET attributes = new_attributes.attributes
FROM new_attributes
WHERE p.id = new_attributes.id
  AND p.attributes IS DISTINCT FROM new_attributes.attributes;

SELECT DISTINCT c.name AS category, p.attributes
FROM products AS p JOIN categories AS c ON c.id = p.category_id
ORDER BY category, attributes;

-- 2. JSONB, текст и фильтрация по фрагменту.
SELECT id, attributes->'color' AS json_color, attributes->>'color' AS text_color
FROM products ORDER BY id LIMIT 3;

SELECT id, attributes
FROM products
WHERE attributes @> '{"color":"red"}'::jsonb
ORDER BY id LIMIT 5;

-- 3. Снимки планов до индексов.
DROP INDEX IF EXISTS idx_products_price;
DROP INDEX IF EXISTS idx_orders_created_at;
DROP INDEX IF EXISTS idx_products_attributes;
ANALYZE products;
ANALYZE orders;

EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title FROM products WHERE price BETWEEN 1080 AND 1090;

EXPLAIN (ANALYZE, BUFFERS)
SELECT id FROM orders WHERE created_at = TIMESTAMPTZ '2026-01-01 12:00:00+00';

EXPLAIN (ANALYZE, BUFFERS)
SELECT id FROM products WHERE attributes @> '{"color":"red"}'::jsonb;

-- 4. B-tree и повтор того же запроса.
CREATE INDEX idx_products_price ON products(price);
CREATE INDEX idx_orders_created_at ON orders(created_at);

EXPLAIN (ANALYZE, BUFFERS)
SELECT id, title FROM products WHERE price BETWEEN 1080 AND 1090;

EXPLAIN (ANALYZE, BUFFERS)
SELECT id FROM orders WHERE created_at = TIMESTAMPTZ '2026-01-01 12:00:00+00';

-- 5. GIN и повтор поиска по фрагменту.
CREATE INDEX idx_products_attributes ON products USING gin(attributes jsonb_path_ops);

EXPLAIN (ANALYZE, BUFFERS)
SELECT id FROM products WHERE attributes @> '{"color":"red"}'::jsonb;

-- 6. Массовая вставка в две одинаковые таблицы.
CREATE TEMP TABLE bench_plain (id bigint, price numeric, attributes jsonb) ON COMMIT DROP;
CREATE TEMP TABLE bench_indexed (LIKE bench_plain) ON COMMIT DROP;
CREATE INDEX ON bench_indexed(price);
CREATE INDEX ON bench_indexed USING gin(attributes jsonb_path_ops);

EXPLAIN (ANALYZE, BUFFERS)
INSERT INTO bench_plain
SELECT n, n % 100, jsonb_build_object('value', n % 10)
FROM generate_series(1, 20000) AS n;

EXPLAIN (ANALYZE, BUFFERS)
INSERT INTO bench_indexed
SELECT n, n % 100, jsonb_build_object('value', n % 10)
FROM generate_series(1, 20000) AS n;

COMMIT;
