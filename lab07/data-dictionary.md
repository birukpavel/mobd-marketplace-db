# Словарь данных

В столбце «NULL» указано, допускается ли отсутствие значения.

## addresses

Адреса доставки, сохранённые пользователями

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `user_id` | `bigint` | нет | — | Владелец адреса |
| `city` | `text` | нет | — | Населённый пункт |
| `street` | `text` | нет | — | Улица |
| `house` | `text` | нет | — | Номер дома, включая корпус или строение |
| `apartment` | `text` | да | — | Квартира или офис; отсутствует для частных домов |

Ограничения

- `ck_addresses_city` — `CHECK ((btrim(city) <> ''::text))`
- `ck_addresses_house` — `CHECK ((btrim(house) <> ''::text))`
- `ck_addresses_street` — `CHECK ((btrim(street) <> ''::text))`
- `fk_addresses_user` — `FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `pk_addresses` — `PRIMARY KEY (id)`

## cart_items

Позиции корзины: ассоциативная таблица связи корзин и товаров

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `cart_id` | `bigint` | нет | — | Корзина; часть составного первичного ключа |
| `product_id` | `bigint` | нет | — | Товар; часть составного первичного ключа |
| `quantity` | `integer` | нет | `1` | Отложенное количество, строго положительно |

Ограничения

- `ck_cart_items_quantity` — `CHECK ((quantity > 0))`
- `fk_cart_items_cart` — `FOREIGN KEY (cart_id) REFERENCES carts(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `fk_cart_items_product` — `FOREIGN KEY (product_id) REFERENCES products(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `pk_cart_items` — `PRIMARY KEY (cart_id, product_id)`

## carts

Корзины покупателей; на пользователя приходится не более одной

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `user_id` | `bigint` | нет | — | Владелец корзины; уникален |
| `created_at` | `timestamp with time zone` | нет | `now()` | Момент создания корзины |

Ограничения

- `fk_carts_user` — `FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `pk_carts` — `PRIMARY KEY (id)`
- `uq_carts_user` — `UNIQUE (user_id)`

## categories

Иерархический классификатор товаров; дерево задано списком смежности

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `parent_id` | `bigint` | да | — | Родительская категория; NULL у категорий верхнего уровня |
| `name` | `text` | нет | — | Название категории, уникально по классификатору |

Ограничения

- `ck_categories_name` — `CHECK ((btrim(name) <> ''::text))`
- `ck_categories_parent` — `CHECK (((parent_id IS NULL) OR (parent_id <> id)))`
- `fk_categories_parent` — `FOREIGN KEY (parent_id) REFERENCES categories(id) ON UPDATE CASCADE ON DELETE RESTRICT`
- `pk_categories` — `PRIMARY KEY (id)`
- `uq_categories_name` — `UNIQUE (name)`

## deliveries

Доставки заказов по сохранённым адресам

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `order_id` | `bigint` | нет | — | Доставляемый заказ; уникален |
| `address_id` | `bigint` | нет | — | Адрес доставки |
| `delivery_status` | `text` | нет | `'pending'::text` | Состояние доставки: pending, shipped, in_transit, delivered, returned |
| `delivery_date` | `timestamp with time zone` | да | — | Фактическая дата завершения доставки; заполнена для delivered и returned |

Ограничения

- `ck_deliveries_date` — `CHECK (((delivery_date IS NOT NULL) = (delivery_status = ANY (ARRAY['delivered'::text, 'returned'::text]))))`
- `ck_deliveries_status` — `CHECK ((delivery_status = ANY (ARRAY['pending'::text, 'shipped'::text, 'in_transit'::text, 'delivered'::text, 'returned'::text])))`
- `fk_deliveries_address` — `FOREIGN KEY (address_id) REFERENCES addresses(id) ON UPDATE CASCADE ON DELETE RESTRICT`
- `fk_deliveries_order` — `FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `pk_deliveries` — `PRIMARY KEY (id)`
- `uq_deliveries_order` — `UNIQUE (order_id)`

## order_items

Позиции заказа: ассоциативная таблица связи заказов и товаров

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `order_id` | `bigint` | нет | — | Заказ; часть составного первичного ключа |
| `product_id` | `bigint` | нет | — | Товар; часть составного первичного ключа |
| `quantity` | `integer` | нет | — | Купленное количество, строго положительно |
| `unit_price` | `numeric(12,2)` | нет | — | Цена единицы на момент покупки; не изменяется вслед за карточкой товара |

Ограничения

- `ck_order_items_quantity` — `CHECK ((quantity > 0))`
- `ck_order_items_unit_price` — `CHECK ((unit_price > (0)::numeric))`
- `fk_order_items_order` — `FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `fk_order_items_product` — `FOREIGN KEY (product_id) REFERENCES products(id) ON UPDATE CASCADE ON DELETE RESTRICT`
- `pk_order_items` — `PRIMARY KEY (order_id, product_id)`

## orders

Оформленные заказы покупателей

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `user_id` | `bigint` | нет | — | Покупатель, оформивший заказ |
| `status` | `text` | нет | `'created'::text` | Стадия жизненного цикла: created, paid, shipped, delivered, cancelled |
| `total_amount` | `numeric(12,2)` | нет | `0` | Итоговая сумма заказа; осознанная денормализация от order_items |
| `created_at` | `timestamp with time zone` | нет | `now()` | Момент оформления заказа |

Ограничения

- `ck_orders_status` — `CHECK ((status = ANY (ARRAY['created'::text, 'paid'::text, 'shipped'::text, 'delivered'::text, 'cancelled'::text])))`
- `ck_orders_total` — `CHECK ((total_amount >= (0)::numeric))`
- `fk_orders_user` — `FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT`
- `pk_orders` — `PRIMARY KEY (id)`

## payments

Оплаты заказов; на заказ приходится не более одной оплаты

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `order_id` | `bigint` | нет | — | Оплачиваемый заказ; уникален |
| `amount` | `numeric(12,2)` | нет | — | Сумма платежа в рублях, строго положительна |
| `status` | `text` | нет | `'pending'::text` | Состояние платежа: pending, succeeded, failed, refunded |
| `paid_at` | `timestamp with time zone` | да | — | Момент проведения платежа; заполнен только для succeeded и refunded |

Ограничения

- `ck_payments_amount` — `CHECK ((amount > (0)::numeric))`
- `ck_payments_paid_at` — `CHECK (((paid_at IS NOT NULL) = (status = ANY (ARRAY['succeeded'::text, 'refunded'::text]))))`
- `ck_payments_status` — `CHECK ((status = ANY (ARRAY['pending'::text, 'succeeded'::text, 'failed'::text, 'refunded'::text])))`
- `fk_payments_order` — `FOREIGN KEY (order_id) REFERENCES orders(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `pk_payments` — `PRIMARY KEY (id)`
- `uq_payments_order` — `UNIQUE (order_id)`

## product_price_audit

История изменения цен товаров

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Идентификатор записи журнала |
| `product_id` | `bigint` | нет | — | Товар, цена которого изменилась |
| `old_price` | `numeric(12,2)` | нет | — | Цена до изменения |
| `new_price` | `numeric(12,2)` | нет | — | Цена после изменения |
| `changed_at` | `timestamp with time zone` | нет | `now()` | Время изменения цены |

Ограничения

- `product_price_audit_product_id_fkey` — `FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE`
- `product_price_audit_pkey` — `PRIMARY KEY (id)`

## products

Карточки товаров, размещённые продавцами

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `seller_id` | `bigint` | нет | — | Продавец, разместивший товар |
| `category_id` | `bigint` | нет | — | Категория классификатора, к которой отнесён товар |
| `title` | `text` | нет | — | Наименование товара; уникально в пределах одного продавца |
| `description` | `text` | да | — | Развёрнутое описание товара |
| `price` | `numeric(12,2)` | нет | — | Текущая цена в рублях; фиксированная точность, строго положительна |
| `is_active` | `boolean` | нет | `true` | Признак публикации: FALSE — товар скрыт из каталога |
| `created_at` | `timestamp with time zone` | нет | `now()` | Момент создания карточки товара |
| `rating` | `numeric(3,2)` | да | — | Средняя оценка из отзывов; NULL при их отсутствии |
| `attributes` | `jsonb` | нет | `'{}'::jsonb` | Характеристики товара в формате JSONB |

Ограничения

- `ck_products_price` — `CHECK ((price > (0)::numeric))`
- `ck_products_title` — `CHECK ((btrim(title) <> ''::text))`
- `fk_products_category` — `FOREIGN KEY (category_id) REFERENCES categories(id) ON UPDATE CASCADE ON DELETE RESTRICT`
- `fk_products_seller` — `FOREIGN KEY (seller_id) REFERENCES sellers(id) ON UPDATE CASCADE ON DELETE RESTRICT`
- `pk_products` — `PRIMARY KEY (id)`
- `uq_products_seller_title` — `UNIQUE (seller_id, title)`

## reviews

Отзывы покупателей о товарах

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `user_id` | `bigint` | нет | — | Автор отзыва |
| `product_id` | `bigint` | нет | — | Товар, к которому оставлен отзыв |
| `score` | `integer` | нет | — | Оценка от 1 до 5 |
| `comment` | `text` | да | — | Текст отзыва; необязателен, оценку можно оставить без слов |
| `created_at` | `timestamp with time zone` | нет | `now()` | Момент публикации отзыва |

Ограничения

- `ck_reviews_score` — `CHECK (((score >= 1) AND (score <= 5)))`
- `fk_reviews_product` — `FOREIGN KEY (product_id) REFERENCES products(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `fk_reviews_user` — `FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `pk_reviews` — `PRIMARY KEY (id)`
- `uq_reviews_user_product` — `UNIQUE (user_id, product_id)`

## sellers

Магазины-продавцы; у каждого ровно один пользователь-владелец

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `user_id` | `bigint` | нет | — | Владелец магазина; уникален — один пользователь, один магазин |
| `store_name` | `text` | нет | — | Витринное название магазина, уникально по площадке |
| `description` | `text` | да | — | Описание магазина для карточки продавца |
| `created_at` | `timestamp with time zone` | нет | `now()` | Момент открытия магазина |

Ограничения

- `ck_sellers_store_name` — `CHECK ((btrim(store_name) <> ''::text))`
- `fk_sellers_user` — `FOREIGN KEY (user_id) REFERENCES users(id) ON UPDATE CASCADE ON DELETE RESTRICT`
- `pk_sellers` — `PRIMARY KEY (id)`
- `uq_sellers_store_name` — `UNIQUE (store_name)`
- `uq_sellers_user` — `UNIQUE (user_id)`

## stock

Складские остатки; первичный ключ совпадает с внешним ключом на товар

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `product_id` | `bigint` | нет | — | Товар; одновременно первичный и внешний ключ |
| `quantity` | `integer` | нет | `0` | Количество, доступное к продаже; не может быть отрицательным |
| `updated_at` | `timestamp with time zone` | нет | `now()` | Момент последнего изменения остатка |

Ограничения

- `ck_stock_quantity` — `CHECK ((quantity >= 0))`
- `fk_stock_product` — `FOREIGN KEY (product_id) REFERENCES products(id) ON UPDATE CASCADE ON DELETE CASCADE`
- `pk_stock` — `PRIMARY KEY (product_id)`

## users

Учётные записи площадки: покупатели, владельцы магазинов, администраторы

| Столбец | Тип | NULL | По умолчанию | Назначение |
|---|---|---|---|---|
| `id` | `bigint` | нет | — | Суррогатный первичный ключ |
| `full_name` | `text` | нет | — | Фамилия, имя и отчество пользователя |
| `email` | `text` | нет | — | Адрес электронной почты, логин; уникален, хранится в нижнем регистре |
| `phone` | `text` | да | — | Телефон из 10–15 цифр с возможным знаком «+». Поле необязательное, заполненные значения уникальны |
| `role` | `text` | нет | `'customer'::text` | Роль: customer — покупатель, seller — владелец магазина, admin — администратор |
| `created_at` | `timestamp with time zone` | нет | `now()` | Момент регистрации учётной записи |

Ограничения

- `ck_users_email` — `CHECK (((email = lower(email)) AND (email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'::text)))`
- `ck_users_full_name` — `CHECK ((btrim(full_name) <> ''::text))`
- `ck_users_phone` — `CHECK ((phone ~ '^\+?[0-9]{10,15}$'::text))`
- `ck_users_role` — `CHECK ((role = ANY (ARRAY['customer'::text, 'seller'::text, 'admin'::text])))`
- `pk_users` — `PRIMARY KEY (id)`
- `uq_users_email` — `UNIQUE (email)`
- `uq_users_phone` — `UNIQUE (phone)`
