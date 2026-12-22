-- Выгрузка словаря данных из системного каталога PostgreSQL.
-- psql -X -At -d marketplace -f lab01/sql/03_data_dictionary.sql

SELECT '# Словарь данных' || E'\n\n'
    || 'В столбце «NULL» указано, допускается ли отсутствие значения.';

SELECT string_agg(section, E'\n' ORDER BY table_name)
FROM (
    SELECT
        c.relname AS table_name,
        E'\n## ' || c.relname || E'\n\n'
        || coalesce(obj_description(c.oid), '') || E'\n\n'
        || E'| Столбец | Тип | NULL | По умолчанию | Назначение |\n'
        || E'|---|---|---|---|---|\n'
        || (
            SELECT string_agg(
                       '| `' || a.attname || '` | `' || format_type(a.atttypid, a.atttypmod) || '` | '
                       || CASE WHEN a.attnotnull THEN 'нет' ELSE 'да' END || ' | '
                       || coalesce('`' || pg_get_expr(ad.adbin, ad.adrelid) || '`', '—') || ' | '
                       || coalesce(col_description(c.oid, a.attnum), '') || ' |',
                       E'\n' ORDER BY a.attnum)
            FROM pg_attribute a
            LEFT JOIN pg_attrdef ad ON ad.adrelid = a.attrelid AND ad.adnum = a.attnum
            WHERE a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped
          )
        || E'\n\nОграничения\n\n'
        || (
            SELECT string_agg('- `' || con.conname || '` — `' || pg_get_constraintdef(con.oid) || '`',
                              E'\n' ORDER BY con.contype, con.conname)
            FROM pg_constraint con
            WHERE con.conrelid = c.oid
          )
        AS section
    FROM pg_class c
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND c.relkind = 'r'
) AS sections;
