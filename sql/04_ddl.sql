BEGIN;

CREATE SCHEMA dw;

-- Reference dimensions are shared rather than repeated as textual fields.
CREATE TABLE dw.dim_country (
    country_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    country_name text NOT NULL UNIQUE
);

CREATE TABLE dw.dim_pet_profile (
    pet_profile_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    pet_type text NOT NULL,
    pet_breed text NOT NULL,
    UNIQUE (pet_type, pet_breed)
);

CREATE TABLE dw.dim_product_category (
    category_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_name text NOT NULL UNIQUE
);

CREATE TABLE dw.dim_pet_category (
    pet_category_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_name text NOT NULL UNIQUE
);

CREATE TABLE dw.dim_brand (
    brand_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    brand_name text NOT NULL UNIQUE
);

CREATE TABLE dw.dim_material (
    material_id integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    material_name text NOT NULL UNIQUE
);

CREATE TABLE dw.dim_date (
    date_id date PRIMARY KEY,
    year smallint NOT NULL,
    quarter smallint NOT NULL CHECK (quarter BETWEEN 1 AND 4),
    month smallint NOT NULL CHECK (month BETWEEN 1 AND 12),
    day smallint NOT NULL CHECK (day BETWEEN 1 AND 31),
    iso_weekday smallint NOT NULL CHECK (iso_weekday BETWEEN 1 AND 7)
);

-- Natural source IDs are only unique inside one file; surrogate keys
-- in the warehouse prevent collisions and make fact references compact.
CREATE TABLE dw.dim_customer (
    customer_key integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_file smallint NOT NULL,
    source_customer_id integer NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    age integer NOT NULL CHECK (age >= 0),
    email text NOT NULL,
    country_id integer NOT NULL REFERENCES dw.dim_country(country_id),
    postal_code text,
    pet_profile_id integer NOT NULL REFERENCES dw.dim_pet_profile(pet_profile_id),
    pet_name text NOT NULL,
    UNIQUE (source_file, source_customer_id)
);

CREATE TABLE dw.dim_seller (
    seller_key integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_file smallint NOT NULL,
    source_seller_id integer NOT NULL,
    first_name text NOT NULL,
    last_name text NOT NULL,
    email text NOT NULL,
    country_id integer NOT NULL REFERENCES dw.dim_country(country_id),
    postal_code text,
    UNIQUE (source_file, source_seller_id)
);

CREATE TABLE dw.dim_product (
    product_key integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_file smallint NOT NULL,
    source_product_id integer NOT NULL,
    name text NOT NULL,
    category_id integer NOT NULL REFERENCES dw.dim_product_category(category_id),
    pet_category_id integer NOT NULL REFERENCES dw.dim_pet_category(pet_category_id),
    brand_id integer NOT NULL REFERENCES dw.dim_brand(brand_id),
    material_id integer NOT NULL REFERENCES dw.dim_material(material_id),
    weight numeric(10,1) NOT NULL CHECK (weight >= 0),
    color text NOT NULL,
    size text NOT NULL,
    description text NOT NULL,
    rating numeric(3,1) NOT NULL CHECK (rating BETWEEN 0 AND 5),
    reviews integer NOT NULL CHECK (reviews >= 0),
    release_date date NOT NULL,
    expiry_date date NOT NULL,
    UNIQUE (source_file, source_product_id)
);

-- The source has no store/supplier IDs. Full entities are identified by
-- verified-unique e-mail addresses rather than by non-unique names.
CREATE TABLE dw.dim_store (
    store_key integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL,
    location text NOT NULL,
    city text NOT NULL,
    state text,
    country_id integer NOT NULL REFERENCES dw.dim_country(country_id),
    phone text NOT NULL,
    email text NOT NULL UNIQUE
);

CREATE TABLE dw.dim_supplier (
    supplier_key integer GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name text NOT NULL,
    contact text NOT NULL,
    email text NOT NULL UNIQUE,
    phone text NOT NULL,
    address text NOT NULL,
    city text NOT NULL,
    country_id integer NOT NULL REFERENCES dw.dim_country(country_id)
);

-- Fact grain: one source row = one sale record. Product price and quantity
-- are source snapshots, whereas sold quantity and total amount are measures
-- of the sale. Never recalculate the supplied total from product_price.
CREATE TABLE dw.fact_sales (
    sale_key bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    source_file smallint NOT NULL CHECK (source_file BETWEEN 0 AND 9),
    source_row_id integer NOT NULL,
    customer_key integer NOT NULL REFERENCES dw.dim_customer(customer_key),
    seller_key integer NOT NULL REFERENCES dw.dim_seller(seller_key),
    product_key integer NOT NULL REFERENCES dw.dim_product(product_key),
    store_key integer NOT NULL REFERENCES dw.dim_store(store_key),
    supplier_key integer NOT NULL REFERENCES dw.dim_supplier(supplier_key),
    sale_date date NOT NULL REFERENCES dw.dim_date(date_id),
    product_price numeric(12,2) NOT NULL CHECK (product_price >= 0),
    product_quantity integer NOT NULL CHECK (product_quantity >= 0),
    sale_quantity integer NOT NULL CHECK (sale_quantity > 0),
    sale_total_price numeric(14,2) NOT NULL CHECK (sale_total_price >= 0),
    UNIQUE (source_file, source_row_id)
);

CREATE INDEX fact_sales_date_idx ON dw.fact_sales(sale_date);
CREATE INDEX fact_sales_product_idx ON dw.fact_sales(product_key);
CREATE INDEX fact_sales_customer_idx ON dw.fact_sales(customer_key);
CREATE INDEX fact_sales_seller_idx ON dw.fact_sales(seller_key);
CREATE INDEX fact_sales_store_idx ON dw.fact_sales(store_key);
CREATE INDEX fact_sales_supplier_idx ON dw.fact_sales(supplier_key);

-- Reconstruct the original record without referring to the staging table.
-- The output columns exactly match public.mock_data (including source_file).
CREATE VIEW dw.v_mock_data AS
SELECT f.source_file, f.source_row_id AS id,
       c.first_name AS customer_first_name, c.last_name AS customer_last_name,
       c.age AS customer_age, c.email AS customer_email,
       cc.country_name AS customer_country, c.postal_code AS customer_postal_code,
       pp.pet_type AS customer_pet_type, c.pet_name AS customer_pet_name,
       pp.pet_breed AS customer_pet_breed,
       s.first_name AS seller_first_name, s.last_name AS seller_last_name,
       s.email AS seller_email, sc.country_name AS seller_country,
       s.postal_code AS seller_postal_code,
       p.name AS product_name, cat.category_name AS product_category,
       f.product_price, f.product_quantity, f.sale_date,
       c.source_customer_id AS sale_customer_id,
       s.source_seller_id AS sale_seller_id,
       p.source_product_id AS sale_product_id,
       f.sale_quantity, f.sale_total_price,
       st.name AS store_name, st.location AS store_location,
       st.city AS store_city, st.state AS store_state,
       stc.country_name AS store_country, st.phone AS store_phone,
       st.email AS store_email, pc.category_name AS pet_category,
       p.weight AS product_weight, p.color AS product_color,
       p.size AS product_size, b.brand_name AS product_brand,
       m.material_name AS product_material, p.description AS product_description,
       p.rating AS product_rating, p.reviews AS product_reviews,
       p.release_date AS product_release_date, p.expiry_date AS product_expiry_date,
       su.name AS supplier_name, su.contact AS supplier_contact,
       su.email AS supplier_email, su.phone AS supplier_phone,
       su.address AS supplier_address, su.city AS supplier_city,
       suc.country_name AS supplier_country
FROM dw.fact_sales f
JOIN dw.dim_customer c ON c.customer_key = f.customer_key
JOIN dw.dim_country cc ON cc.country_id = c.country_id
JOIN dw.dim_pet_profile pp ON pp.pet_profile_id = c.pet_profile_id
JOIN dw.dim_seller s ON s.seller_key = f.seller_key
JOIN dw.dim_country sc ON sc.country_id = s.country_id
JOIN dw.dim_product p ON p.product_key = f.product_key
JOIN dw.dim_product_category cat ON cat.category_id = p.category_id
JOIN dw.dim_pet_category pc ON pc.pet_category_id = p.pet_category_id
JOIN dw.dim_brand b ON b.brand_id = p.brand_id
JOIN dw.dim_material m ON m.material_id = p.material_id
JOIN dw.dim_store st ON st.store_key = f.store_key
JOIN dw.dim_country stc ON stc.country_id = st.country_id
JOIN dw.dim_supplier su ON su.supplier_key = f.supplier_key
JOIN dw.dim_country suc ON suc.country_id = su.country_id;

COMMIT;
