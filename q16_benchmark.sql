-- Одинаковый аналитический запрос для замера Bronze с разными кодеками.
-- В каталоге bronze; масштаб sf1.
SELECT
    p.brand,
    p.type,
    p.size,
    count(DISTINCT ps.suppkey) AS supplier_cnt
FROM bronze.lakehouse.raw_partsupp ps
JOIN bronze.lakehouse.raw_part p
  ON p.partkey = ps.partkey
JOIN bronze.lakehouse.raw_supplier s
  ON s.suppkey = ps.suppkey
WHERE p.brand <> 'Brand#45'
  AND p.type NOT LIKE 'MEDIUM POLISHED%'
  AND p.size IN (49, 14, 23, 45, 19, 3, 36, 9)
  AND NOT (s.comment LIKE '%Customer%Complaints%')
GROUP BY p.brand, p.type, p.size
