DROP TABLE IF EXISTS test CASCADE;
DROP TABLE IF EXISTS spec CASCADE;

CREATE TABLE spec (
    id          integer PRIMARY KEY,
    table_name  text NOT NULL,
    column_name text NOT NULL,
    max_value   bigint NOT NULL
);
INSERT INTO spec VALUES (1, 'spec', 'id', 1);
sql
CREATE OR REPLACE FUNCTION sync_max()
RETURNS trigger AS $$
BEGIN
    UPDATE spec
    SET max_value = NEW.id
    WHERE table_name = TG_TABLE_NAME
      AND column_name = 'id'
      AND max_value < NEW.id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE OR REPLACE FUNCTION get_next_id(p_table_name text, p_column_name text)
RETURNS bigint AS $$
DECLARE
    v_max  bigint;
    v_next bigint;
BEGIN
    SELECT max_value INTO v_max
    FROM spec
    WHERE table_name = p_table_name AND column_name = p_column_name;

    IF v_max IS NOT NULL THEN
        UPDATE spec SET max_value = v_max + 1
        WHERE table_name = p_table_name AND column_name = p_column_name;
        RETURN v_max + 1;
    END IF;

    EXECUTE format('SELECT COALESCE(MAX(%I), 0) FROM %I',
                   p_column_name, p_table_name) INTO v_max;
    v_next := v_max + 1;

    INSERT INTO spec (id, table_name, column_name, max_value)
    VALUES ((SELECT max_value FROM spec WHERE table_name='spec' AND column_name='id') + 1,
            p_table_name, p_column_name, v_next);

    BEGIN
        EXECUTE format(
            'CREATE TRIGGER trg_%s AFTER INSERT ON %I
             FOR EACH ROW EXECUTE FUNCTION sync_max()',
            p_table_name, p_table_name);
    EXCEPTION WHEN duplicate_object THEN
        NULL;
    END;

    RETURN v_next;
END;
$$ LANGUAGE plpgsql;

CREATE TABLE test (id bigint);

SELECT get_next_id('test', 'id');          -- 1

INSERT INTO test (id) VALUES (30);

SELECT max_value FROM spec WHERE table_name='test' AND column_name='id';   -- 30

SELECT get_next_id('test', 'id');          -- 31

INSERT INTO test (id) VALUES (3);

SELECT max_value FROM spec WHERE table_name='test' AND column_name='id';   -- 30

SELECT get_next_id('test', 'id');          -- 32

SELECT * FROM spec;                        -- весь реестр

SELECT tgname FROM pg_trigger WHERE NOT tgisinternal;   -- trg_test



