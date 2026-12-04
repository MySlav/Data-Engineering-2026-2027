-- =====================================================================================
--  Data Engineering – Exercise 9: PREPARATION   (run ONCE, in database transactional)
-- =====================================================================================
--  pgAdmin: Servers → Algebra Bernays - Data Engineering → Databases → transactional
--           → right-click → Query Tool → paste this whole file → F5.
--  Result: the message "✅ Schema ex9, ex9.category_tree and ex9.check_task are ready."
--
--  Creates
--    • extension tablefunc (the function crosstab for section 6) – part of PostgreSQL, just switched on,
--    • schema ex9 with a small table ex9.category_tree (a hierarchy above our 10 categories, for the recursive queries),
--    • function ex9.check_task(task, query) – runs your query and compares its result with the expected one.
--      Only summaries (md5) are compared – the solutions are not stored here. The function only reads data.
--  The shop tables are not changed. Running this file again does no harm. To remove everything:  DROP SCHEMA ex9 CASCADE;
-- =====================================================================================

DO $$
BEGIN
    IF current_database() <> 'transactional' THEN
        RAISE EXCEPTION 'You are connected to database "%". Open the Query Tool on database transactional and run this file again.', current_database();
    END IF;
    IF to_regclass('public.customer') IS NULL OR to_regclass('raw.product_feed') IS NULL THEN
        RAISE EXCEPTION 'The shop tables (customer, raw.product_feed …) are missing. Is this the SQL pod of the course? See environment/README.md.';
    END IF;
END
$$;

CREATE EXTENSION IF NOT EXISTS tablefunc;

CREATE SCHEMA IF NOT EXISTS ex9;
COMMENT ON SCHEMA ex9 IS 'Exercise 9 – advanced SQL';

DROP TABLE IF EXISTS ex9.category_tree;
CREATE TABLE ex9.category_tree (
    id_node     integer PRIMARY KEY,
    node_name   varchar(40) NOT NULL,
    parent_id   integer REFERENCES ex9.category_tree (id_node),   -- NULL = the root
    category_id integer REFERENCES public.category (id_category)  -- only the leaves = the shop categories
);
INSERT INTO ex9.category_tree (id_node, node_name, parent_id, category_id) VALUES
    ( 1, 'All products',        NULL, NULL),
    ( 2, 'Computing',              1, NULL),
    ( 3, 'Peripherals',            2, NULL),
    ( 4, 'Mobile',                 1, NULL),
    ( 5, 'Entertainment',          1, NULL),
    ( 6, 'Home',                   1, NULL),
    (11, 'Laptops',                2,    1),
    (12, 'Networking',             2,   10),
    (13, 'Monitors',               3,    4),
    (14, 'Accessories',            3,    6),
    (15, 'Smartphones',            4,    2),
    (16, 'Tablets',                4,    3),
    (17, 'Audio',                  5,    5),
    (18, 'Gaming',                 5,    7),
    (19, 'Cameras',                5,    9),
    (20, 'Smart Home',             6,    8);

CREATE OR REPLACE FUNCTION ex9.check_task(task text, query text)
RETURNS text
LANGUAGE plpgsql
AS $fn$
DECLARE
    t    text := trim(coalesce(task, ''));
    q    text;
    n    bigint;
    h    text;
    hr   text;
    e    record;
BEGIN
    SELECT * INTO e
    FROM (VALUES
        ('0', 1, '5d9bd8b7cdfc94ad8781bb297758584b', NULL),
        ('1.1', 50, 'a5479e959de3c1d78d6ba75173f4dc6e', NULL),
        ('1.2', 10, '5f97d7e351712b66f1ff858cc23589eb', '1bcb0c9ae77d2c15b3579cdb002ad754'),
        ('2.1', 104, '4260f972176b1830ceec64dcdcbac9ef', NULL),
        ('2.2', 3, 'ecba91d4172874517c7396858dc60550', NULL),
        ('2.3', 2, 'fbedabc98900c5e66cc2a8adc2c9c22b', NULL),
        ('2.4', 16, 'a5e2d64664a6af97de6872f4c1d5116c', NULL),
        ('3.1', 57, '64804d6fbc9a2e5a0b3fd565c6b09aa7', NULL),
        ('3.2', 2, '500b384e05b95ae74f4b11f4505d43ba', NULL),
        ('4.1', 28, '7a05673abb38840f9809cb47b00bc67a', NULL),
        ('4.2', 7, 'c37a80ee2f9a02a254f93b40ad43340e', NULL),
        ('5.1', 3, '5df04526aa033813f930003ca9eaaaf7', '876e40f86b7e5609de589f26224e58e5'),
        ('5.2', 15, 'ad1e2c5b2891ce6cbc4e4807a5e64d98', '2789463e7abb60ded1868ce47907983a'),
        ('6.1', 6, '7b8a74c95f8c655f8972a65909f7eb5e', '7b8a74c95f8c655f8972a65909f7eb5e'),
        ('8.1', 6, '962fd61a9cb249512be4284346e6e17f', '962fd61a9cb249512be4284346e6e17f'),
        ('8.2', 4, '5f2584c41bd5b34e92ff335808f9db98', '71f4439187c0670f3ba9631569422b62'),
        ('8.3', 47, 'b3abcb1120ee2cb3e15abd449ac6c866', '63fc89d7577c74907b8ad4a56594026a')
    ) AS v(label, n_rows, hash_sorted, hash_ordered)
    WHERE v.label = t;

    IF NOT FOUND THEN
        RETURN '⚠️ There is no task ' || coalesce(task, 'NULL') || '. Labels look like ''2.1''.';
    END IF;

    q := regexp_replace(coalesce(query, ''), ';\s*$', '');          -- a semicolon at the end is fine
    IF btrim(regexp_replace(q, '--[^\n]*', '', 'g'), E' \t\r\n') = '' THEN
        RETURN '✏️ Task ' || t || ': there is no query between $$ and $$ yet.';
    END IF;

    BEGIN
        -- numbers are compared without trailing zeros (22.50 = 22.5, 3.0 = 3), so the rounding style does not matter
        EXECUTE format($q$SELECT count(*), md5(coalesce(string_agg(r, E'\n' ORDER BY r COLLATE "C"), '')),
       md5(coalesce(string_agg(r, E'\n' ORDER BY rn), ''))
FROM (SELECT regexp_replace(regexp_replace(t::text, '(\.[0-9]*?)0+(?=[^0-9]|$)', '\1', 'g'), '([0-9])\.(?=[^0-9]|$)', '\1', 'g') AS r,
             row_number() OVER () AS rn
      FROM (%s
) t) x$q$, q) INTO n, h, hr;
    EXCEPTION WHEN OTHERS THEN
        RETURN '❌ Task ' || t || ': the query returns an error – ' || SQLERRM;
    END;

    IF n <> e.n_rows THEN
        RETURN format('❌ Task %s: the query returns %s rows, expected %s. Check the JOIN type (INNER / LEFT), where the conditions are (ON or WHERE), DISTINCT and the set operator.',
                      t, n, e.n_rows);
    ELSIF h <> e.hash_sorted THEN
        RETURN format('❌ Task %s: the number of rows is right (%s), but the values are not. Check the columns (exactly those from the task, in that order), count(*) vs count(column), and the conditions.',
                      t, n);
    ELSIF e.hash_ordered IS NOT NULL AND hr <> e.hash_ordered THEN
        RETURN '🟡 Task ' || t || ': the rows are right, but the order is not. Check ORDER BY (ASC / DESC, and the second sort column).';
    END IF;
    RETURN '✅ Task ' || t || ': correct!';
END
$fn$;

SELECT '✅ Schema ex9, ex9.category_tree and ex9.check_task are ready.' AS message;
