-- МОБД. ЛР №1. Схема БД маркетплейса. PostgreSQL 15+.
--
-- Повторный запуск пересоздаёт схему с нуля (данные теряются).
-- Всё в одной транзакции: при ошибке полуготовой схемы не остаётся.
--
--   createdb marketplace
--   psql -d marketplace -f 01_schema.sql

BEGIN;

-- Удаляем таблицы в обратном порядке без каскадного удаления зависимых объектов.
DROP TABLE IF EXISTS deliveries;
DROP TABLE IF EXISTS payments;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS reviews;
DROP TABLE IF EXISTS cart_items;
DROP TABLE IF EXISTS carts;
DROP TABLE IF EXISTS stock;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS categories;
DROP TABLE IF EXISTS addresses;
DROP TABLE IF EXISTS sellers;
DROP TABLE IF EXISTS users;

-- 1. users. Все роли в одной таблице: атрибуты одинаковы, а один человек
-- бывает и покупателем, и владельцем магазина.
CREATE TABLE users (
    id         BIGINT      GENERATED ALWAYS AS IDENTITY,
    full_name  TEXT        NOT NULL,
    email      TEXT        NOT NULL,
    phone      TEXT,
    role       TEXT        NOT NULL DEFAULT 'customer',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT pk_users           PRIMARY KEY (id),
    CONSTRAINT uq_users_email     UNIQUE (email),
    CONSTRAINT uq_users_phone     UNIQUE (phone),
    CONSTRAINT ck_users_full_name CHECK (btrim(full_name) <> ''),
    -- В нижнем регистре UNIQUE исключает дубли с разным регистром.
    CONSTRAINT ck_users_email     CHECK (
                                      email = lower(email)
                                      AND email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'
                                  ),
    CONSTRAINT ck_users_phone     CHECK (phone ~ '^\+?[0-9]{10,15}$'),
    CONSTRAINT ck_users_role      CHECK (role IN ('customer', 'seller', 'admin'))
);

-- 2. sellers. Связь с users 1:0..1 — кардинальность держит UNIQUE (user_id),
-- без него получилось бы «один ко многим».
CREATE TABLE sellers (
    id          BIGINT      GENERATED ALWAYS AS IDENTITY,
    user_id     BIGINT      NOT NULL,
    store_name  TEXT        NOT NULL,
    description TEXT,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT pk_sellers            PRIMARY KEY (id),
    CONSTRAINT uq_sellers_user       UNIQUE (user_id),
    CONSTRAINT uq_sellers_store_name UNIQUE (store_name),
    CONSTRAINT fk_sellers_user       FOREIGN KEY (user_id) REFERENCES users (id)
                                         ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_sellers_store_name CHECK (btrim(store_name) <> '')
);

-- 3. addresses — адреса доставки.
CREATE TABLE addresses (
    id        BIGINT GENERATED ALWAYS AS IDENTITY,
    user_id   BIGINT NOT NULL,
    city      TEXT   NOT NULL,
    street    TEXT   NOT NULL,
    house     TEXT   NOT NULL,
    apartment TEXT,

    CONSTRAINT pk_addresses        PRIMARY KEY (id),
    CONSTRAINT fk_addresses_user   FOREIGN KEY (user_id) REFERENCES users (id)
                                       ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT ck_addresses_city   CHECK (btrim(city) <> ''),
    CONSTRAINT ck_addresses_street CHECK (btrim(street) <> ''),
    CONSTRAINT ck_addresses_house  CHECK (btrim(house) <> '')
);

-- 4. categories. Иерархия списком смежности: parent_id ссылается на эту же
-- таблицу, у корней NULL.
CREATE TABLE categories (
    id        BIGINT GENERATED ALWAYS AS IDENTITY,
    parent_id BIGINT,
    name      TEXT   NOT NULL,

    CONSTRAINT pk_categories        PRIMARY KEY (id),
    CONSTRAINT uq_categories_name   UNIQUE (name),
    CONSTRAINT fk_categories_parent FOREIGN KEY (parent_id) REFERENCES categories (id)
                                        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_categories_name   CHECK (btrim(name) <> ''),
    -- петля длины 1; циклы длиннее декларативно не ловятся — работа №3
    CONSTRAINT ck_categories_parent CHECK (parent_id IS NULL OR parent_id <> id)
);

-- 5. products. Цена в NUMERIC(12,2): фиксированная точность, без ошибок
-- округления.
CREATE TABLE products (
    id          BIGINT        GENERATED ALWAYS AS IDENTITY,
    seller_id   BIGINT        NOT NULL,
    category_id BIGINT        NOT NULL,
    title       TEXT          NOT NULL,
    description TEXT,
    price       NUMERIC(12,2) NOT NULL,
    is_active   BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ   NOT NULL DEFAULT now(),

    CONSTRAINT pk_products              PRIMARY KEY (id),
    CONSTRAINT uq_products_seller_title UNIQUE (seller_id, title),
    CONSTRAINT fk_products_seller       FOREIGN KEY (seller_id) REFERENCES sellers (id)
                                            ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_products_category     FOREIGN KEY (category_id) REFERENCES categories (id)
                                            ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_products_title        CHECK (btrim(title) <> ''),
    CONSTRAINT ck_products_price        CHECK (price > 0)
);

-- 6. stock. PK = внешний ключ на товар: строка остатка не существует
-- отдельно от товара, свой id был бы лишним столбцом.
CREATE TABLE stock (
    product_id BIGINT      NOT NULL,
    quantity   INTEGER     NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT pk_stock          PRIMARY KEY (product_id),
    CONSTRAINT fk_stock_product  FOREIGN KEY (product_id) REFERENCES products (id)
                                     ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT ck_stock_quantity CHECK (quantity >= 0)
);

-- 7. carts. Одна корзина на пользователя — UNIQUE (user_id).
CREATE TABLE carts (
    id         BIGINT      GENERATED ALWAYS AS IDENTITY,
    user_id    BIGINT      NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT pk_carts      PRIMARY KEY (id),
    CONSTRAINT uq_carts_user UNIQUE (user_id),
    CONSTRAINT fk_carts_user FOREIGN KEY (user_id) REFERENCES users (id)
                                 ON UPDATE CASCADE ON DELETE CASCADE
);

-- 8. cart_items. Ассоциативная таблица M:N (carts x products). Составной PK
-- запрещает дубли позиций. Цены нет: корзина показывает актуальную.
CREATE TABLE cart_items (
    cart_id    BIGINT  NOT NULL,
    product_id BIGINT  NOT NULL,
    quantity   INTEGER NOT NULL DEFAULT 1,

    CONSTRAINT pk_cart_items          PRIMARY KEY (cart_id, product_id),
    CONSTRAINT fk_cart_items_cart     FOREIGN KEY (cart_id) REFERENCES carts (id)
                                          ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_cart_items_product  FOREIGN KEY (product_id) REFERENCES products (id)
                                          ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT ck_cart_items_quantity CHECK (quantity > 0)
);

-- 9. orders. total_amount — осознанная денормализация: вычислим из
-- order_items, но хранится ради списков заказов. Триггер — работа №5.
CREATE TABLE orders (
    id           BIGINT        GENERATED ALWAYS AS IDENTITY,
    user_id      BIGINT        NOT NULL,
    status       TEXT          NOT NULL DEFAULT 'created',
    total_amount NUMERIC(12,2) NOT NULL DEFAULT 0,
    created_at   TIMESTAMPTZ   NOT NULL DEFAULT now(),

    CONSTRAINT pk_orders        PRIMARY KEY (id),
    CONSTRAINT fk_orders_user   FOREIGN KEY (user_id) REFERENCES users (id)
                                    ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_orders_status CHECK (status IN ('created', 'paid', 'shipped', 'delivered', 'cancelled')),
    CONSTRAINT ck_orders_total  CHECK (total_amount >= 0)
);

-- 10. order_items. Вторая ассоциативная таблица M:N. unit_price — не дубль
-- products.price, а цена на момент покупки: карточка меняется, заказ нет.
CREATE TABLE order_items (
    order_id   BIGINT        NOT NULL,
    product_id BIGINT        NOT NULL,
    quantity   INTEGER       NOT NULL,
    unit_price NUMERIC(12,2) NOT NULL,

    CONSTRAINT pk_order_items           PRIMARY KEY (order_id, product_id),
    CONSTRAINT fk_order_items_order     FOREIGN KEY (order_id) REFERENCES orders (id)
                                            ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_order_items_product   FOREIGN KEY (product_id) REFERENCES products (id)
                                            ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_order_items_quantity  CHECK (quantity > 0),
    CONSTRAINT ck_order_items_unit_price CHECK (unit_price > 0)
);

-- 11. payments. 1:0..1 к заказу. ck_payments_paid_at связывает два столбца:
-- дата стоит тогда и только тогда, когда деньги прошли.
CREATE TABLE payments (
    id       BIGINT        GENERATED ALWAYS AS IDENTITY,
    order_id BIGINT        NOT NULL,
    amount   NUMERIC(12,2) NOT NULL,
    status   TEXT          NOT NULL DEFAULT 'pending',
    paid_at  TIMESTAMPTZ,

    CONSTRAINT pk_payments         PRIMARY KEY (id),
    CONSTRAINT uq_payments_order   UNIQUE (order_id),
    CONSTRAINT fk_payments_order   FOREIGN KEY (order_id) REFERENCES orders (id)
                                       ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT ck_payments_amount  CHECK (amount > 0),
    CONSTRAINT ck_payments_status  CHECK (status IN ('pending', 'succeeded', 'failed', 'refunded')),
    CONSTRAINT ck_payments_paid_at CHECK ((paid_at IS NOT NULL) = (status IN ('succeeded', 'refunded')))
);

-- 12. reviews. UNIQUE (user_id, product_id) — один отзыв на товар
-- от пользователя.
CREATE TABLE reviews (
    id         BIGINT      GENERATED ALWAYS AS IDENTITY,
    user_id    BIGINT      NOT NULL,
    product_id BIGINT      NOT NULL,
    score      INTEGER     NOT NULL,
    comment    TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),

    CONSTRAINT pk_reviews              PRIMARY KEY (id),
    CONSTRAINT uq_reviews_user_product UNIQUE (user_id, product_id),
    CONSTRAINT fk_reviews_user         FOREIGN KEY (user_id) REFERENCES users (id)
                                           ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_reviews_product      FOREIGN KEY (product_id) REFERENCES products (id)
                                           ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT ck_reviews_score        CHECK (score BETWEEN 1 AND 5)
);

-- 13. deliveries. RESTRICT по адресу: адрес активной доставки не удалить.
CREATE TABLE deliveries (
    id              BIGINT      GENERATED ALWAYS AS IDENTITY,
    order_id        BIGINT      NOT NULL,
    address_id      BIGINT      NOT NULL,
    delivery_status TEXT        NOT NULL DEFAULT 'pending',
    delivery_date   TIMESTAMPTZ,

    CONSTRAINT pk_deliveries         PRIMARY KEY (id),
    CONSTRAINT uq_deliveries_order   UNIQUE (order_id),
    CONSTRAINT fk_deliveries_order   FOREIGN KEY (order_id) REFERENCES orders (id)
                                         ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_deliveries_address FOREIGN KEY (address_id) REFERENCES addresses (id)
                                         ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT ck_deliveries_status  CHECK (delivery_status IN ('pending', 'shipped', 'in_transit', 'delivered', 'returned')),
    CONSTRAINT ck_deliveries_date    CHECK ((delivery_date IS NOT NULL) = (delivery_status IN ('delivered', 'returned')))
);

-- Словарь данных хранится в самой базе (ТЗ п.6): виден по \d+ имя_таблицы
-- и выгружается скриптом 03_data_dictionary.sql.

COMMENT ON TABLE users IS 'Учётные записи площадки: покупатели, владельцы магазинов, администраторы';
COMMENT ON COLUMN users.id         IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN users.full_name  IS 'Фамилия, имя и отчество пользователя';
COMMENT ON COLUMN users.email      IS 'Адрес электронной почты, логин; уникален, хранится в нижнем регистре';
COMMENT ON COLUMN users.phone      IS 'Телефон из 10–15 цифр с возможным знаком «+». Поле необязательное, заполненные значения уникальны';
COMMENT ON COLUMN users.role       IS 'Роль: customer — покупатель, seller — владелец магазина, admin — администратор';
COMMENT ON COLUMN users.created_at IS 'Момент регистрации учётной записи';

COMMENT ON TABLE sellers IS 'Магазины-продавцы; у каждого ровно один пользователь-владелец';
COMMENT ON COLUMN sellers.id          IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN sellers.user_id     IS 'Владелец магазина; уникален — один пользователь, один магазин';
COMMENT ON COLUMN sellers.store_name  IS 'Витринное название магазина, уникально по площадке';
COMMENT ON COLUMN sellers.description IS 'Описание магазина для карточки продавца';
COMMENT ON COLUMN sellers.created_at  IS 'Момент открытия магазина';

COMMENT ON TABLE addresses IS 'Адреса доставки, сохранённые пользователями';
COMMENT ON COLUMN addresses.id        IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN addresses.user_id   IS 'Владелец адреса';
COMMENT ON COLUMN addresses.city      IS 'Населённый пункт';
COMMENT ON COLUMN addresses.street    IS 'Улица';
COMMENT ON COLUMN addresses.house     IS 'Номер дома, включая корпус или строение';
COMMENT ON COLUMN addresses.apartment IS 'Квартира или офис; отсутствует для частных домов';

COMMENT ON TABLE categories IS 'Иерархический классификатор товаров; дерево задано списком смежности';
COMMENT ON COLUMN categories.id        IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN categories.parent_id IS 'Родительская категория; NULL у категорий верхнего уровня';
COMMENT ON COLUMN categories.name      IS 'Название категории, уникально по классификатору';

COMMENT ON TABLE products IS 'Карточки товаров, размещённые продавцами';
COMMENT ON COLUMN products.id          IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN products.seller_id   IS 'Продавец, разместивший товар';
COMMENT ON COLUMN products.category_id IS 'Категория классификатора, к которой отнесён товар';
COMMENT ON COLUMN products.title       IS 'Наименование товара; уникально в пределах одного продавца';
COMMENT ON COLUMN products.description IS 'Развёрнутое описание товара';
COMMENT ON COLUMN products.price       IS 'Текущая цена в рублях; фиксированная точность, строго положительна';
COMMENT ON COLUMN products.is_active   IS 'Признак публикации: FALSE — товар скрыт из каталога';
COMMENT ON COLUMN products.created_at  IS 'Момент создания карточки товара';

COMMENT ON TABLE stock IS 'Складские остатки; первичный ключ совпадает с внешним ключом на товар';
COMMENT ON COLUMN stock.product_id IS 'Товар; одновременно первичный и внешний ключ';
COMMENT ON COLUMN stock.quantity   IS 'Количество, доступное к продаже; не может быть отрицательным';
COMMENT ON COLUMN stock.updated_at IS 'Момент последнего изменения остатка';

COMMENT ON TABLE carts IS 'Корзины покупателей; на пользователя приходится не более одной';
COMMENT ON COLUMN carts.id         IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN carts.user_id    IS 'Владелец корзины; уникален';
COMMENT ON COLUMN carts.created_at IS 'Момент создания корзины';

COMMENT ON TABLE cart_items IS 'Позиции корзины: ассоциативная таблица связи корзин и товаров';
COMMENT ON COLUMN cart_items.cart_id    IS 'Корзина; часть составного первичного ключа';
COMMENT ON COLUMN cart_items.product_id IS 'Товар; часть составного первичного ключа';
COMMENT ON COLUMN cart_items.quantity   IS 'Отложенное количество, строго положительно';

COMMENT ON TABLE orders IS 'Оформленные заказы покупателей';
COMMENT ON COLUMN orders.id           IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN orders.user_id      IS 'Покупатель, оформивший заказ';
COMMENT ON COLUMN orders.status       IS 'Стадия жизненного цикла: created, paid, shipped, delivered, cancelled';
COMMENT ON COLUMN orders.total_amount IS 'Итоговая сумма заказа; осознанная денормализация от order_items';
COMMENT ON COLUMN orders.created_at   IS 'Момент оформления заказа';

COMMENT ON TABLE order_items IS 'Позиции заказа: ассоциативная таблица связи заказов и товаров';
COMMENT ON COLUMN order_items.order_id   IS 'Заказ; часть составного первичного ключа';
COMMENT ON COLUMN order_items.product_id IS 'Товар; часть составного первичного ключа';
COMMENT ON COLUMN order_items.quantity   IS 'Купленное количество, строго положительно';
COMMENT ON COLUMN order_items.unit_price IS 'Цена единицы на момент покупки; не изменяется вслед за карточкой товара';

COMMENT ON TABLE payments IS 'Оплаты заказов; на заказ приходится не более одной оплаты';
COMMENT ON COLUMN payments.id       IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN payments.order_id IS 'Оплачиваемый заказ; уникален';
COMMENT ON COLUMN payments.amount   IS 'Сумма платежа в рублях, строго положительна';
COMMENT ON COLUMN payments.status   IS 'Состояние платежа: pending, succeeded, failed, refunded';
COMMENT ON COLUMN payments.paid_at  IS 'Момент проведения платежа; заполнен только для succeeded и refunded';

COMMENT ON TABLE reviews IS 'Отзывы покупателей о товарах';
COMMENT ON COLUMN reviews.id         IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN reviews.user_id    IS 'Автор отзыва';
COMMENT ON COLUMN reviews.product_id IS 'Товар, к которому оставлен отзыв';
COMMENT ON COLUMN reviews.score      IS 'Оценка от 1 до 5';
COMMENT ON COLUMN reviews.comment    IS 'Текст отзыва; необязателен, оценку можно оставить без слов';
COMMENT ON COLUMN reviews.created_at IS 'Момент публикации отзыва';

COMMENT ON TABLE deliveries IS 'Доставки заказов по сохранённым адресам';
COMMENT ON COLUMN deliveries.id              IS 'Суррогатный первичный ключ';
COMMENT ON COLUMN deliveries.order_id        IS 'Доставляемый заказ; уникален';
COMMENT ON COLUMN deliveries.address_id      IS 'Адрес доставки';
COMMENT ON COLUMN deliveries.delivery_status IS 'Состояние доставки: pending, shipped, in_transit, delivered, returned';
COMMENT ON COLUMN deliveries.delivery_date   IS 'Фактическая дата завершения доставки; заполнена для delivered и returned';

COMMIT;
