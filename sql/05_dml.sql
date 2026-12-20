BEGIN;

-- Rebuild the analytical model deterministically. All referenced tables
-- are included in this single TRUNCATE; no CASCADE is necessary.
TRUNCATE TABLE dw.fact_sales, dw.dim_customer, dw.dim_seller, dw.dim_product,
    dw.dim_store, dw.dim_supplier, dw.dim_date, dw.dim_country,
    dw.dim_pet_profile, dw.dim_product_category, dw.dim_pet_category,
    dw.dim_brand, dw.dim_material RESTART IDENTITY;

INSERT INTO dw.dim_country (country_name)
SELECT customer_country FROM public.mock_data
UNION SELECT seller_country FROM public.mock_data
UNION SELECT store_country FROM public.mock_data
UNION SELECT supplier_country FROM public.mock_data
ORDER BY 1;

INSERT INTO dw.dim_pet_profile (pet_type, pet_breed)
SELECT DISTINCT customer_pet_type, customer_pet_breed
FROM public.mock_data ORDER BY 1, 2;

INSERT INTO dw.dim_product_category (category_name)
SELECT DISTINCT product_category FROM public.mock_data ORDER BY 1;

INSERT INTO dw.dim_pet_category (category_name)
SELECT DISTINCT pet_category FROM public.mock_data ORDER BY 1;

INSERT INTO dw.dim_brand (brand_name)
SELECT DISTINCT product_brand FROM public.mock_data ORDER BY 1;

INSERT INTO dw.dim_material (material_name)
SELECT DISTINCT product_material FROM public.mock_data ORDER BY 1;

INSERT INTO dw.dim_date (date_id, year, quarter, month, day, iso_weekday)
SELECT DISTINCT sale_date,
       EXTRACT(YEAR FROM sale_date)::smallint,
       EXTRACT(QUARTER FROM sale_date)::smallint,
       EXTRACT(MONTH FROM sale_date)::smallint,
       EXTRACT(DAY FROM sale_date)::smallint,
       EXTRACT(ISODOW FROM sale_date)::smallint
FROM public.mock_data ORDER BY 1;

INSERT INTO dw.dim_customer
    (source_file, source_customer_id, first_name, last_name, age, email,
     country_id, postal_code, pet_profile_id, pet_name)
SELECT DISTINCT r.source_file, r.sale_customer_id,
       r.customer_first_name, r.customer_last_name, r.customer_age,
       r.customer_email, c.country_id, r.customer_postal_code,
       pp.pet_profile_id, r.customer_pet_name
FROM public.mock_data r
JOIN dw.dim_country c ON c.country_name = r.customer_country
JOIN dw.dim_pet_profile pp ON pp.pet_type = r.customer_pet_type
                          AND pp.pet_breed = r.customer_pet_breed
ORDER BY 1, 2;

INSERT INTO dw.dim_seller
    (source_file, source_seller_id, first_name, last_name, email, country_id, postal_code)
SELECT DISTINCT r.source_file, r.sale_seller_id, r.seller_first_name,
       r.seller_last_name, r.seller_email, c.country_id, r.seller_postal_code
FROM public.mock_data r
JOIN dw.dim_country c ON c.country_name = r.seller_country
ORDER BY 1, 2;

INSERT INTO dw.dim_product
    (source_file, source_product_id, name, category_id, pet_category_id,
     brand_id, material_id, weight, color, size, description, rating, reviews,
     release_date, expiry_date)
SELECT DISTINCT r.source_file, r.sale_product_id, r.product_name, cat.category_id,
       pc.pet_category_id, b.brand_id, m.material_id,
       r.product_weight, r.product_color, r.product_size, r.product_description,
       r.product_rating, r.product_reviews, r.product_release_date, r.product_expiry_date
FROM public.mock_data r
JOIN dw.dim_product_category cat ON cat.category_name = r.product_category
JOIN dw.dim_pet_category pc ON pc.category_name = r.pet_category
JOIN dw.dim_brand b ON b.brand_name = r.product_brand
JOIN dw.dim_material m ON m.material_name = r.product_material
ORDER BY 1, 2;

INSERT INTO dw.dim_store (name, location, city, state, country_id, phone, email)
SELECT DISTINCT r.store_name, r.store_location, r.store_city,
       r.store_state, c.country_id, r.store_phone, r.store_email
FROM public.mock_data r
JOIN dw.dim_country c ON c.country_name = r.store_country
ORDER BY r.store_email;

INSERT INTO dw.dim_supplier (name, contact, email, phone, address, city, country_id)
SELECT DISTINCT r.supplier_name, r.supplier_contact, r.supplier_email,
       r.supplier_phone, r.supplier_address, r.supplier_city, c.country_id
FROM public.mock_data r
JOIN dw.dim_country c ON c.country_name = r.supplier_country
ORDER BY r.supplier_email;

INSERT INTO dw.fact_sales
    (source_file, source_row_id, customer_key, seller_key, product_key, store_key,
     supplier_key, sale_date, product_price, product_quantity, sale_quantity, sale_total_price)
SELECT r.source_file, r.id, c.customer_key, s.seller_key, p.product_key,
       st.store_key, su.supplier_key, r.sale_date, r.product_price,
       r.product_quantity, r.sale_quantity, r.sale_total_price
FROM public.mock_data r
JOIN dw.dim_customer c ON c.source_file = r.source_file
                      AND c.source_customer_id = r.sale_customer_id
JOIN dw.dim_seller s ON s.source_file = r.source_file
                    AND s.source_seller_id = r.sale_seller_id
JOIN dw.dim_product p ON p.source_file = r.source_file
                     AND p.source_product_id = r.sale_product_id
JOIN dw.dim_store st ON st.email = r.store_email
JOIN dw.dim_supplier su ON su.email = r.supplier_email
JOIN dw.dim_date d ON d.date_id = r.sale_date
ORDER BY r.source_file, r.id;

COMMIT;
