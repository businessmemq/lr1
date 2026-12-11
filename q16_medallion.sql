-- Практическая №1, вариант Q16 (TPC-H sf1)
-- Предварительные условия:
-- 1) работает стек MinIO/Silo + PostgreSQL + Lakekeeper + Trino (гайд-лейкхаус.md);
-- 2) в Trino созданы каталоги tpch, bronze, silver, gold;
-- 3) warehouse bronze/silver/gold и схемы lakehouse доступны текущему пользователю.
--
-- Выполняй блоки последовательно. Таблицы создаются в Iceberg через Trino;
-- исходные данные читаются из встроенного TPC-H connector.

-- Кодек задаётся session property, а не CREATE TABLE property.
SET SESSION bronze.compression_codec = 'ZSTD';
SET SESSION silver.compression_codec = 'ZSTD';
SET SESSION gold.compression_codec = 'ZSTD';

CREATE SCHEMA IF NOT EXISTS bronze.lakehouse;
CREATE SCHEMA IF NOT EXISTS silver.lakehouse;
CREATE SCHEMA IF NOT EXISTS gold.lakehouse;

-- Чтобы полностью повторить загрузку, сначала удали существующие таблицы.
DROP TABLE IF EXISTS gold.lakehouse.supplier_count_by_part_group;
DROP TABLE IF EXISTS silver.lakehouse.eligible_part_suppliers;
DROP TABLE IF EXISTS silver.lakehouse.eligible_suppliers;
DROP TABLE IF EXISTS silver.lakehouse.eligible_parts;
DROP TABLE IF EXISTS bronze.lakehouse.raw_supplier;
DROP TABLE IF EXISTS bronze.lakehouse.raw_partsupp;
DROP TABLE IF EXISTS bronze.lakehouse.raw_part;

-- BRONZE: проекция исходных таблиц без фильтрации строк.
CREATE TABLE bronze.lakehouse.raw_part
WITH (format = 'PARQUET')
AS
SELECT partkey, brand, type, size
FROM tpch.sf1.part;

CREATE TABLE bronze.lakehouse.raw_partsupp
WITH (format = 'PARQUET')
AS
SELECT partkey, suppkey
FROM tpch.sf1.partsupp;

CREATE TABLE bronze.lakehouse.raw_supplier
WITH (format = 'PARQUET')
AS
SELECT suppkey, comment
FROM tpch.sf1.supplier;

-- Проверить Bronze; это также демонстрация выбранного инструмента поверх Bronze.
SHOW TABLES FROM bronze.lakehouse;
SELECT * FROM bronze.lakehouse.raw_part LIMIT 10;
SELECT count(*) AS rows_part FROM bronze.lakehouse.raw_part;
SELECT count(*) AS rows_partsupp FROM bronze.lakehouse.raw_partsupp;
SELECT count(*) AS rows_supplier FROM bronze.lakehouse.raw_supplier;

-- SILVER: детали, удовлетворяющие условиям Q16.
CREATE TABLE silver.lakehouse.eligible_parts
WITH (format = 'PARQUET')
AS
SELECT partkey, brand, type, size
FROM bronze.lakehouse.raw_part
WHERE brand <> 'Brand#45'
  AND type NOT LIKE 'MEDIUM POLISHED%'
  AND size IN (49, 14, 23, 45, 19, 3, 36, 9);

-- SILVER: поставщики без комментария о жалобах.
CREATE TABLE silver.lakehouse.eligible_suppliers
WITH (format = 'PARQUET')
AS
SELECT s.suppkey
FROM bronze.lakehouse.raw_supplier s
WHERE NOT (s.comment LIKE '%Customer%Complaints%');

-- SILVER: только связи подходящих деталей с разрешёнными поставщиками.
CREATE TABLE silver.lakehouse.eligible_part_suppliers
WITH (format = 'PARQUET')
AS
SELECT p.partkey, ps.suppkey, p.brand, p.type, p.size
FROM silver.lakehouse.eligible_parts p
JOIN bronze.lakehouse.raw_partsupp ps
  ON ps.partkey = p.partkey
JOIN silver.lakehouse.eligible_suppliers s
  ON s.suppkey = ps.suppkey;

-- GOLD: ответ Q16 — количество уникальных поставщиков на группу деталей.
CREATE TABLE gold.lakehouse.supplier_count_by_part_group
WITH (format = 'PARQUET')
AS
SELECT brand, type, size, count(DISTINCT suppkey) AS supplier_cnt
FROM silver.lakehouse.eligible_part_suppliers
GROUP BY brand, type, size;

SELECT brand, type, size, supplier_cnt
FROM gold.lakehouse.supplier_count_by_part_group
ORDER BY supplier_cnt DESC, brand, type, size;

-- Сверка результата Gold с исходной формулировкой Q16 на TPC-H.
-- Результаты должны совпадать, если Bronze/Silver были построены из того же sf1.
WITH expected AS (
    SELECT p.brand, p.type, p.size, count(DISTINCT ps.suppkey) AS supplier_cnt
    FROM tpch.sf1.partsupp ps
    JOIN tpch.sf1.part p ON p.partkey = ps.partkey
    WHERE p.brand <> 'Brand#45'
      AND p.type NOT LIKE 'MEDIUM POLISHED%'
      AND p.size IN (49, 14, 23, 45, 19, 3, 36, 9)
      AND NOT EXISTS (
          SELECT 1
          FROM tpch.sf1.supplier s
          WHERE s.suppkey = ps.suppkey
            AND s.comment LIKE '%Customer%Complaints%'
      )
    GROUP BY p.brand, p.type, p.size
)
SELECT count(*) AS mismatched_groups
FROM expected e
FULL OUTER JOIN gold.lakehouse.supplier_count_by_part_group g
  ON e.brand = g.brand AND e.type = g.type AND e.size = g.size
WHERE e.supplier_cnt IS DISTINCT FROM g.supplier_cnt;

-- Повторяемый замер: Bronze построен с ZSTD через session property.
-- Измерь время одного и того же запроса, например:
--   SELECT brand, type, size, count(DISTINCT suppkey)
--   FROM bronze.lakehouse.raw_partsupp ps
--   JOIN bronze.lakehouse.raw_part p ON p.partkey = ps.partkey
--   GROUP BY brand, type, size;
--
-- Для второго прогона удали и пересоздай только Bronze таблицы после
-- SET SESSION bronze.compression_codec = 'GZIP' (временно замени ZSTD на GZIP),
-- затем повтори тот же запрос и сравни фактическое время и объёмы объектов MinIO.
-- Проведи 3-5 прогонов каждого варианта, отбрось первый прогрев и сравни медиану.
-- Не сравнивай один холодный запуск с одним тёплым.
