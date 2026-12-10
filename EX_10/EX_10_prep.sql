-- =====================================================================================
--  Data Engineering – Exercise 10: PREPARATION   (run ONCE, in database transactional)
-- =====================================================================================
--  pgAdmin: Servers → Algebra Bernays - Data Engineering → Databases → transactional
--           → right-click → Query Tool → paste this whole file → F5.   (It takes a few seconds.)
--  Result: the message "✅ Schema ex10 is ready: …"
--
--  Creates schema ex10 with
--    • ex10.mini_order – 8 orders of 2 customers, small enough to compute window functions by hand,
--    • ex10.orders     – a view: every order of the shop with its amount (customer_id, order_id, order_date, order_amount, status),
--    • ex10.big_order  – 400 000 generated orders (about 30 MB) for the execution plans of section 6,
--    • ex10.check_task(task, query)    – runs your query and compares its result with the expected one,
--    • ex10.check_answer(task, answer) – checks a prediction / a chosen letter and gives a hint for typical mistakes.
--      Only summaries (md5) are compared – the solutions are not stored here. The functions only read data.
--  The shop tables are not changed. Running this file again does no harm. To remove everything:  DROP SCHEMA ex10 CASCADE;
-- =====================================================================================

DO $$
BEGIN
    IF current_database() <> 'transactional' THEN
        RAISE EXCEPTION 'You are connected to database "%". Open the Query Tool on database transactional and run this file again.', current_database();
    END IF;
    IF to_regclass('public.customer_order') IS NULL OR to_regclass('raw.customer_signup') IS NULL THEN
        RAISE EXCEPTION 'The shop tables (customer_order, raw.customer_signup …) are missing. Is this the SQL pod of the course? See environment/README.md.';
    END IF;
END
$$;

CREATE SCHEMA IF NOT EXISTS ex10;
COMMENT ON SCHEMA ex10 IS 'Exercise 10 – window functions, GROUP BY extensions, EXPLAIN, standardization';

DROP TABLE IF EXISTS ex10.mini_order;
CREATE TABLE ex10.mini_order (
    customer_id  integer,
    order_id     integer PRIMARY KEY,
    order_date   date,
    order_amount numeric(10, 2)
);
INSERT INTO ex10.mini_order VALUES
    (1, 1, '2026-01-05', 100),
    (1, 2, '2026-01-12',  50),
    (1, 3, '2026-01-12', 200),
    (1, 4, '2026-02-01', 300),
    (1, 5, '2026-02-20', 200),
    (2, 6, '2026-01-03', 250),
    (2, 7, '2026-01-20', 120),
    (2, 8, '2026-02-02', 120);

CREATE OR REPLACE VIEW ex10.orders AS
SELECT o.customer_id,
       o.id_customer_order               AS order_id,
       o.order_date::date                AS order_date,
       sum(oi.quantity * oi.unit_price)  AS order_amount,
       o.status
FROM customer_order o
JOIN order_item oi ON oi.customer_order_id = o.id_customer_order
GROUP BY o.id_customer_order, o.customer_id, o.order_date, o.status;

DROP TABLE IF EXISTS ex10.big_order;
CREATE TABLE ex10.big_order (
    id_big_order integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    customer_id  integer       NOT NULL,
    order_date   date          NOT NULL,
    amount       numeric(10, 2) NOT NULL,
    status       varchar(20)   NOT NULL
);
INSERT INTO ex10.big_order (customer_id, order_date, amount, status)
SELECT 1 + (g * 7919) % 20000,                                 -- 20 000 customers, 20 orders each
       date '2024-01-01' + ((g * 31) % 1000)::int,
       round(10 + ((g * 137) % 5000) / 3.0, 2),
       (ARRAY['delivered', 'delivered', 'delivered', 'returned', 'cancelled'])[1 + g % 5]
FROM generate_series(1::bigint, 400000) AS g;
ANALYZE ex10.big_order;                                         -- fresh statistics for the planner

CREATE OR REPLACE FUNCTION ex10.check_task(task text, query text)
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
        ('1.1', 512, 'e3b87df22f3481ae53d027492ff99afd', NULL),
        ('1.2', 33, '2ee8d1b472772c3f3732de78da69e51d', '2ee8d1b472772c3f3732de78da69e51d'),
        ('2.1', 12, 'ff07dbd19a1db1e305b3db08bd5a5d7b', NULL),
        ('2.2', 41, '6db886529e796c28ea70a2fe5fcb32cf', NULL),
        ('3.1', 512, '06af347180c41d960c874e31844282b8', NULL),
        ('3.2', 93, '35e68941b7f3f864049af207288302e6', NULL),
        ('5.1', 41, 'ddba18cfeef4b30a7c35b527a415a45c', NULL),
        ('7.1', 4, '1c6c16743188d77d0f3522f7fb4deee1', NULL),
        ('9.1', 33, '2577dafc5d8668148af453401398295a', '2577dafc5d8668148af453401398295a'),
        ('9.2', 4, '13b806345772c7ca5a8ba82ba8f6491f', '13b806345772c7ca5a8ba82ba8f6491f'),
        ('9.3', 5, 'b69df6c94fe8bb2d6afe903290e7174d', '8ca1e3e809737459378beb57ee9cfe7c')
    ) AS v(label, n_rows, hash_sorted, hash_ordered)
    WHERE v.label = t;

    IF NOT FOUND THEN
        RETURN '⚠️ There is no query task ' || coalesce(task, 'NULL') || '. Labels look like ''2.1''; predictions are checked with ex10.check_answer.';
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
        RETURN format('❌ Task %s: the query returns %s rows, expected %s. Check PARTITION BY, the filter on the window result (rank = 1 / rn = 1), DISTINCT and GROUP BY / ROLLUP.',
                      t, n, e.n_rows);
    ELSIF h <> e.hash_sorted THEN
        RETURN format('❌ Task %s: the number of rows is right (%s), but the values are not. Check the columns (exactly those from the task, in that order), PARTITION BY, and ORDER BY inside OVER (it changes the frame!).',
                      t, n);
    ELSIF e.hash_ordered IS NOT NULL AND hr <> e.hash_ordered THEN
        RETURN '🟡 Task ' || t || ': the rows are right, but the order is not. Check the ORDER BY at the END of the query (ASC / DESC, the second sort column).';
    END IF;
    RETURN '✅ Task ' || t || ': correct!';
END
$fn$;

CREATE OR REPLACE FUNCTION ex10.check_answer(task text, answer text)
RETURNS text
LANGUAGE plpgsql
AS $fn$
DECLARE
    t  text := trim(coalesce(task, ''));
    a  text := replace(regexp_replace(lower(coalesce(answer, '')), '[[:space:].]', '', 'g'), ';', ',');   -- '1, 2; 3' = '1,2,3'
    n  integer;
    e  record;
    h  record;
BEGIN
    SELECT * INTO e
    FROM (VALUES
        ('1.P', 5, 'c2d72fbb1f67d97691d402d6bbf1809e', 'values', 'ORDER BY makes it a RUNNING total, and with the default RANGE frame both orders of 12 Jan (peers) enter together: 350, 350.'),
        ('2.P', 8, '4bea57fce2b9917c3ccddf900607bacd', 'values', 'RANK shares the rank on ties and skips after them (1, 2, 2, 4); PARTITION BY restarts it for customer 2.'),
        ('3.Q', 1, '92eb5ffee6ae2fec3ad71c777531578f', 'letters', 'ORDER BY inside OVER ends the frame at the current row, so max() becomes a RUNNING maximum – the largest order SO FAR.'),
        ('6.P', 2, '6c02169d6863771eb89db3257753f660', 'letters', '20 of 400 000 rows → the index pays off; almost all rows → reading the whole table once is cheaper.'),
        ('8.P', 2, '6c02169d6863771eb89db3257753f660', 'letters', 'pandas .std() divides by n − 1 (ddof=1), StandardScaler by n (ddof=0).')
    ) AS v(label, n_values, hash, what, why)
    WHERE v.label = t;

    IF NOT FOUND THEN
        RETURN '⚠️ There is no prediction ' || coalesce(task, 'NULL') || '. Labels look like ''1.P''; query tasks are checked with ex10.check_task.';
    END IF;
    IF a = '' THEN
        RETURN '✏️ Task ' || t || ': no answer yet – write it between the quotes.';
    END IF;
    IF md5(a) = e.hash THEN
        RETURN '✅ Task ' || t || ': correct! ' || e.why || ' Now run the query below and see it for yourself.';
    END IF;

    SELECT * INTO h
    FROM (VALUES
        ('1.P', 'c4ef581426b2d9512bf0195bbfb7d2f6', 'that is ROWS (row by row). The default frame with ORDER BY is RANGE – orders 2 and 3 have the SAME order_date (12 Jan), they are peers and enter the frame together.'),
        ('1.P', '17d817bed7f222cec738560f19d0a8f8', 'that would be the result WITHOUT ORDER BY (the whole partition). ORDER BY inside OVER turns the total into a running total.'),
        ('1.P', 'edaf56230fa9dd021882438166178335', 'close – but rows with the same order_date (orders 2 and 3) are peers: with the default RANGE frame both get the same value.'),
        ('1.P', 'a33502ca22e77f91f1e39314287c1bbc', 'close – but rows with the same order_date (orders 2 and 3) are peers: with the default RANGE frame both get the same value.'),
        ('2.P', '663237be769516edf1f9b7cc0b8caca9', 'that is DENSE_RANK (no gaps). RANK skips after a tie: two rows share 2, so the next one is 4.'),
        ('2.P', '261ad319d3b25329592e73340696e0f9', 'that is ROW_NUMBER (always unique). RANK gives tied values (200, 200 and 120, 120) the same rank.'),
        ('2.P', '81856353f15a350d00e96dd23ea0f7c9', 'PARTITION BY customer_id restarts the ranking for every customer – customer 2 starts again at 1.'),
        ('2.P', '18328372e3700e8289272135f3705c6c', 'PARTITION BY customer_id restarts the ranking for every customer – customer 2 starts again at 1.'),
        ('2.P', '567c8efde0c992547111988b5d9b1bbb', 'PARTITION BY customer_id restarts the ranking for every customer – and RANK (not DENSE_RANK) skips after a tie.'),
        ('3.Q', '0cc175b9c0f1b6a831c399e269772661', 'A has no ORDER BY, so its frame is the whole partition: it shows 300 (the real maximum) in every row.'),
        ('3.Q', '4a8a08f09d37b73795649038408b5f33', 'C has no PARTITION BY – it runs over BOTH customers by date, so customer 2''s order of 250 (3 Jan) counts too.'),
        ('6.P', '378d88827d4408b7b035421c41fbfa91', 'for (2) almost every row matches. Jumping through the index to 398 000 rows one by one is slower than reading the table from start to end – the planner knows the numbers (statistics) and picks Seq Scan.'),
        ('6.P', '2162a6d090e02bb59421e0ed43f89dc1', 'for (1) only 20 of 400 000 rows match – that is exactly what the index is for.'),
        ('6.P', 'b345e1dc09f20fdefdea469f09167892', 'the other way round: few matching rows → index, almost all rows → Seq Scan.'),
        ('8.P', '2162a6d090e02bb59421e0ed43f89dc1', 'pandas is the exception: Series.std() and DataFrame.std() use ddof=1 (the sample standard deviation) by default.'),
        ('8.P', '378d88827d4408b7b035421c41fbfa91', 'scikit-learn''s StandardScaler always uses the population standard deviation (ddof=0), like np.std().'),
        ('8.P', 'b345e1dc09f20fdefdea469f09167892', 'the other way round: pandas → ddof=1 (sample), StandardScaler → ddof=0 (population).')
    ) AS v(label, hash, hint)
    WHERE v.label = t AND v.hash = md5(a);
    IF FOUND THEN
        RETURN '❌ Task ' || t || ': not quite – ' || h.hint;
    END IF;

    n := coalesce(array_length(string_to_array(a, ','), 1), 0);
    IF n <> e.n_values THEN
        RETURN format('❌ Task %s: you wrote %s %s, expected %s.', t, n, e.what, e.n_values);
    END IF;
    RETURN '❌ Task ' || t || ': not quite. Run the query below and compare it with your answer, value by value.';
END
$fn$;

SELECT '✅ Schema ex10 is ready: mini_order (8 rows), orders (' || (SELECT count(*) FROM ex10.orders) || ' orders), big_order ('
       || (SELECT count(*) FROM ex10.big_order) || ' rows), check_task and check_answer.' AS message;
