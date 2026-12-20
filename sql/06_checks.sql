-- Fail the initialization if any source row or attribute was lost.
DO $$
BEGIN
    IF (SELECT COUNT(*) FROM public.mock_data) <> 10000 THEN
        RAISE EXCEPTION 'Expected 10000 staging rows';
    END IF;
    IF (SELECT COUNT(*) FROM (
            SELECT source_file FROM public.mock_data
            GROUP BY source_file HAVING COUNT(*) = 1000
        ) AS batches) <> 10 THEN
        RAISE EXCEPTION 'Expected ten source files with 1000 rows each';
    END IF;
    IF (SELECT COUNT(*) FROM dw.fact_sales) <> 10000 THEN
        RAISE EXCEPTION 'Expected 10000 fact rows';
    END IF;
    IF (SELECT SUM(sale_quantity) FROM dw.fact_sales) <> 54623
        OR (SELECT SUM(sale_total_price) FROM dw.fact_sales) <> 2529852.12 THEN
        RAISE EXCEPTION 'Fact measures differ from the original CSV files';
    END IF;
    IF EXISTS (
        (SELECT * FROM public.mock_data EXCEPT ALL SELECT * FROM dw.v_mock_data)
        UNION ALL
        (SELECT * FROM dw.v_mock_data EXCEPT ALL SELECT * FROM public.mock_data)
    ) THEN
        RAISE EXCEPTION 'Round-trip verification failed: source and warehouse differ';
    END IF;
    RAISE NOTICE 'OK: 10000 records, 54623 units, 2529852.12 total; all source attributes match';
END $$;

SELECT 'mock_data' AS table_name, COUNT(*) AS records FROM public.mock_data
UNION ALL SELECT 'fact_sales', COUNT(*) FROM dw.fact_sales
UNION ALL SELECT 'dim_customer', COUNT(*) FROM dw.dim_customer
UNION ALL SELECT 'dim_seller', COUNT(*) FROM dw.dim_seller
UNION ALL SELECT 'dim_product', COUNT(*) FROM dw.dim_product
UNION ALL SELECT 'dim_store', COUNT(*) FROM dw.dim_store
UNION ALL SELECT 'dim_supplier', COUNT(*) FROM dw.dim_supplier
UNION ALL SELECT 'dim_date', COUNT(*) FROM dw.dim_date
UNION ALL SELECT 'dim_country', COUNT(*) FROM dw.dim_country
UNION ALL SELECT 'dim_pet_profile', COUNT(*) FROM dw.dim_pet_profile
UNION ALL SELECT 'dim_product_category', COUNT(*) FROM dw.dim_product_category
UNION ALL SELECT 'dim_pet_category', COUNT(*) FROM dw.dim_pet_category
UNION ALL SELECT 'dim_brand', COUNT(*) FROM dw.dim_brand
UNION ALL SELECT 'dim_material', COUNT(*) FROM dw.dim_material;

SELECT COUNT(*) AS sale_records, SUM(sale_quantity) AS units_sold,
       SUM(sale_total_price) AS revenue
FROM dw.fact_sales;

-- Example analytics: sales by product category and calendar month.
SELECT d.year, d.month, cat.category_name,
       COUNT(*) AS sales_count, SUM(f.sale_quantity) AS units_sold,
       SUM(f.sale_total_price) AS revenue
FROM dw.fact_sales f
JOIN dw.dim_date d ON d.date_id = f.sale_date
JOIN dw.dim_product p ON p.product_key = f.product_key
JOIN dw.dim_product_category cat ON cat.category_id = p.category_id
GROUP BY d.year, d.month, cat.category_name
ORDER BY d.year, d.month, cat.category_name;

-- Example analytics: sales by customer country.
SELECT c.country_name, COUNT(*) AS sales_count,
       SUM(f.sale_total_price) AS revenue
FROM dw.fact_sales f
JOIN dw.dim_customer cu ON cu.customer_key = f.customer_key
JOIN dw.dim_country c ON c.country_id = cu.country_id
GROUP BY c.country_name
ORDER BY revenue DESC, c.country_name
LIMIT 10;
