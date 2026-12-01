DROP FUNCTION IF EXISTS get_next_id(text, text);
DROP TABLE IF EXISTS test2 CASCADE;
DROP TABLE IF EXISTS test CASCADE;
DROP TABLE IF EXISTS spec CASCADE;

CREATE TABLE spec (
    id          int PRIMARY KEY,
    table_name  text NOT NULL,
    column_name text NOT NULL,
    max_value   bigint NOT NULL,
    UNIQUE (table_name, column_name)
);

INSERT INTO spec (id, table_name, column_name, max_value)
VALUES (1, 'spec', 'id', 1);

CREATE OR REPLACE FUNCTION get_next_id(p_table_name text, p_column_name text)
RETURNS bigint AS $$
DECLARE
    v_max_val     bigint;
    v_next_val    bigint;
    v_new_spec_id bigint;
BEGIN
    SELECT max_value INTO v_max_val
    FROM spec
    WHERE table_name  = p_table_name
      AND column_name = p_column_name;

    IF v_max_val IS NOT NULL THEN
        v_next_val := v_max_val + 1;
        UPDATE spec
        SET max_value = v_next_val
        WHERE table_name  = p_table_name
          AND column_name = p_column_name;
        RETURN v_next_val;
    ELSE
        EXECUTE format(
            'SELECT COALESCE(MAX(%I), 0) FROM %I',
            p_column_name, p_table_name
        ) INTO v_max_val;
        v_next_val := v_max_val + 1;
        v_new_spec_id := get_next_id('spec', 'id');

        INSERT INTO spec (id, table_name, column_name, max_value)
        VALUES (v_new_spec_id, p_table_name, p_column_name, v_next_val);
        RETURN v_next_val;
    END IF;
END;
$$ LANGUAGE plpgsql;

SELECT get_next_id('spec', 'id');
SELECT * FROM spec ORDER BY id;          -- (1, spec, id, 2)

SELECT get_next_id('spec', 'id');
SELECT * FROM spec ORDER BY id;          -- (1, spec, id, 3)

CREATE TABLE test (id bigint);
INSERT INTO test (id) VALUES (10);

SELECT get_next_id('test', 'id');
SELECT * FROM spec ORDER BY id;          -- (1, spec, id, 4), (4, test, id, 11)

-- 6.5. Повтор: ожидаем 12
SELECT get_next_id('test', 'id');
SELECT * FROM spec ORDER BY id;          -- (4, test, id, 12)

CREATE TABLE test2 (num_value1 bigint, num_value2 bigint);

SELECT get_next_id('test2', 'num_value1');
SELECT * FROM spec ORDER BY id;

SELECT get_next_id('test2', 'num_value1');
SELECT * FROM spec ORDER BY id;          -- (5, test2, num_value1, 2)

INSERT INTO test2 (num_value1, num_value2) VALUES (2, 13);

SELECT get_next_id('test2', 'num_value2');
SELECT * FROM spec ORDER BY id;

SELECT get_next_id('test2', 'num_value1') AS r1;
SELECT get_next_id('test2', 'num_value1') AS r2;
SELECT get_next_id('test2', 'num_value1') AS r3;
SELECT get_next_id('test2', 'num_value1') AS r4;
SELECT get_next_id('test2', 'num_value1') AS r5;
SELECT * FROM spec ORDER BY id;          -- (5, test2, num_value1, 7)