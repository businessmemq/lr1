-- Вернуть Bronze к основному варианту ZSTD после сравнительного замера GZIP.
SET SESSION bronze.compression_codec = 'ZSTD';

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
