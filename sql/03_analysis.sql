-- Source profiling before defining entity keys and measurement grain.
SELECT source_file, COUNT(*) AS row_count, COUNT(DISTINCT id) AS unique_ids
FROM public.mock_data GROUP BY source_file ORDER BY source_file;

SELECT COUNT(*) AS total_rows, COUNT(DISTINCT id) AS distinct_id,
       COUNT(DISTINCT (source_file, id)) AS distinct_row_key,
       COUNT(DISTINCT (source_file, sale_customer_id)) AS customer_keys,
       COUNT(DISTINCT (source_file, sale_seller_id)) AS seller_keys,
       COUNT(DISTINCT (source_file, sale_product_id)) AS product_keys,
       COUNT(DISTINCT store_email) AS store_keys,
       COUNT(DISTINCT supplier_email) AS supplier_keys,
       COUNT(DISTINCT product_name) AS product_names
FROM public.mock_data;

SELECT COUNT(*) FILTER (WHERE customer_postal_code IS NULL) AS missing_customer_postal,
       COUNT(*) FILTER (WHERE seller_postal_code IS NULL) AS missing_seller_postal,
       COUNT(*) FILTER (WHERE store_state IS NULL) AS missing_store_state,
       COUNT(*) FILTER (WHERE product_price * sale_quantity <> sale_total_price)
           AS total_not_equal_price_times_quantity
FROM public.mock_data;

SELECT product_name, product_category, COUNT(*) AS observations
FROM public.mock_data GROUP BY product_name, product_category
ORDER BY product_name, product_category;

SELECT COUNT(*) AS records, SUM(sale_quantity) AS sold_quantity,
       SUM(sale_total_price) AS sales_amount, MIN(sale_date) AS first_sale,
       MAX(sale_date) AS last_sale
FROM public.mock_data;
