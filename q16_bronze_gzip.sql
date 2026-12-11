-- Пересоздать Bronze для опыта со сжатием GZIP.
-- Выполнять после первоначального создания Bronze с ZSTD и замеров ZSTD.
-- SELECT из q16_benchmark.sql остаётся неизменным.

SET SESSION bronze.compression_codec = 'GZIP';

DROP TABLE bronze.lakehouse.raw_part;
DROP TABLE bronze.lakehouse.raw_partsupp;
DROP TABLE bronze.lakehouse.raw_supplier;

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

SELECT 'raw_part' AS table_name, count(*) AS rows
FROM bronze.lakehouse.raw_part
UNION ALL
SELECT 'raw_partsupp', count(*) FROM bronze.lakehouse.raw_partsupp
UNION ALL
SELECT 'raw_supplier', count(*) FROM bronze.lakehouse.raw_supplier;
