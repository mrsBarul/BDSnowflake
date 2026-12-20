"""Profile the original CSV files without installing any dependencies."""

import csv
from collections import Counter
from decimal import Decimal
from pathlib import Path


def main():
    directory = Path(__file__).resolve().parents[1] / "исходные данные"
    all_rows = []
    for source_file in range(10):
        filename = "MOCK_DATA.csv" if source_file == 0 else f"MOCK_DATA ({source_file}).csv"
        with (directory / filename).open(encoding="utf-8", newline="") as stream:
            reader = csv.DictReader(stream)
            assert len(reader.fieldnames) == 50, filename
            rows = list(reader)
        assert len(rows) == 1000, filename
        assert all(
            len(row) == 50 and None not in row
            and all(value is not None for value in row.values())
            for row in rows
        ), filename
        for key in ("id", "sale_customer_id", "sale_seller_id", "sale_product_id"):
            assert len({row[key] for row in rows}) == 1000, (filename, key)
        all_rows.extend((source_file, row) for row in rows)
        print(f"{filename}: {len(rows)} rows")

    rows = [row for _, row in all_rows]
    assert len(rows) == 10000
    assert len({(source, row["id"]) for source, row in all_rows}) == 10000
    assert len({row["store_email"] for row in rows}) == 10000
    assert len({row["supplier_email"] for row in rows}) == 10000

    total = sum(Decimal(row["sale_total_price"]) for row in rows)
    quantity = sum(int(row["sale_quantity"]) for row in rows)
    mismatches = sum(
        Decimal(row["product_price"]) * int(row["sale_quantity"])
        != Decimal(row["sale_total_price"])
        for row in rows
    )
    assert total == Decimal("2529852.12")
    assert quantity == 54623
    assert mismatches == 10000

    print(f"\nRaw rows: {len(rows)}")
    print(f"Distinct id (without source_file): {len({row['id'] for row in rows})}")
    print(f"Distinct source_file + id: {len({(source, row['id']) for source, row in all_rows})}")
    print(f"Sold quantity: {quantity}")
    print(f"Sales amount: {total}")
    print(f"Price x quantity mismatches: {mismatches}")

    countries = {row[key] for row in rows for key in (
        "customer_country", "seller_country", "store_country", "supplier_country"
    )}
    profiles = {(row["customer_pet_type"], row["customer_pet_breed"]) for row in rows}
    print(f"Countries: {len(countries)}")
    print(f"Pet profiles: {len(profiles)}")

    for key in ("sale_date", "product_category", "pet_category", "product_brand",
                "product_material", "customer_postal_code", "seller_postal_code",
                "store_state"):
        counts = Counter(row[key] for row in rows)
        print(f"{key}: distinct={len(counts) - int('' in counts)}, missing={counts['']}")
    print("SOURCE CHECK: OK")


if __name__ == "__main__":
    main()
