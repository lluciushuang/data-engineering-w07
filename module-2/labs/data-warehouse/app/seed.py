import csv
import os
import sys
import time
from pathlib import Path

import duckdb

DEFAULT_CUSTOMERS_CSV = os.getenv("CUSTOMERS_CSV", "customers_nonstandard.csv")
DEFAULT_PRODUCTS_CSV = os.getenv("PRODUCTS_CSV", "products_nonstandard.csv")
DEFAULT_TRANSACTIONS_CSV = os.getenv("TRANSACTIONS_CSV", "transactions_nonstandard.csv")


class DuckDBOLAP:
    """DuckDB loader for CSV-based raw data."""

    def __init__(self):
        duckdb_path = os.getenv("DUCKDB_PATH", "/workspace/data/dev.duckdb")
        self.conn = duckdb.connect(duckdb_path)
        print(f"✓ Connected to DuckDB: {duckdb_path}")

    def setup(self):
        """Create raw tables that match the CSV schema."""
        self.conn.execute("DROP TABLE IF EXISTS transactions")
        self.conn.execute("DROP TABLE IF EXISTS products")
        self.conn.execute("DROP TABLE IF EXISTS customers")

        self.conn.execute(
            """
            CREATE TABLE customers (
                customer_id VARCHAR,
                name VARCHAR,
                email VARCHAR,
                city VARCHAR,
                country VARCHAR,
                signup_date VARCHAR
            )
            """
        )

        self.conn.execute(
            """
            CREATE TABLE products (
                product_id VARCHAR,
                name VARCHAR,
                category VARCHAR,
                price VARCHAR,
                cost VARCHAR
            )
            """
        )

        self.conn.execute(
            """
            CREATE TABLE transactions (
                transaction_id VARCHAR,
                customer_id VARCHAR,
                product_id VARCHAR,
                quantity VARCHAR,
                transaction_date VARCHAR,
                total_amount VARCHAR
            )
            """
        )

        print("✓ DuckDB raw schema created")

    def load_data(self, customers, products, transactions):
        self.conn.executemany(
            "INSERT INTO customers VALUES (?,?,?,?,?,?)",
            customers,
        )
        self.conn.executemany(
            "INSERT INTO products VALUES (?,?,?,?,?)",
            products,
        )
        self.conn.executemany(
            "INSERT INTO transactions VALUES (?,?,?,?,?,?)",
            transactions,
        )

    def close(self):
        self.conn.close()


def resolve_input_path(path_str: str) -> Path:
    """Resolve a CSV path from cwd, env, or this script's directory."""
    candidate = Path(path_str)
    if candidate.exists():
        return candidate.resolve()

    script_dir = Path(__file__).resolve().parent
    alt = script_dir / path_str
    if alt.exists():
        return alt.resolve()

    raise FileNotFoundError(
        f"CSV file not found: {path_str}. "
        f"Checked: {candidate.resolve()} and {alt.resolve()}"
    )


def read_csv_rows(csv_path: str, expected_columns: list[str]) -> list[tuple[str, ...]]:
    """Read a CSV as raw strings and validate its header."""
    path = resolve_input_path(csv_path)
    print(f"• Reading {path}")

    with path.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)

        if reader.fieldnames != expected_columns:
            raise ValueError(
                "Unexpected columns in "
                f"{path.name}. Expected {expected_columns}, got {reader.fieldnames}"
            )

        rows: list[tuple[str, ...]] = []
        for row in reader:
            rows.append(tuple("" if row[col] is None else str(row[col]) for col in expected_columns))

    print(f"✓ Loaded {len(rows):,} rows from {path.name}")
    return rows


def load_csv_data(
    customers_csv: str = DEFAULT_CUSTOMERS_CSV,
    products_csv: str = DEFAULT_PRODUCTS_CSV,
    transactions_csv: str = DEFAULT_TRANSACTIONS_CSV,
) -> tuple[list[tuple[str, ...]], list[tuple[str, ...]], list[tuple[str, ...]]]:
    customers = read_csv_rows(
        customers_csv,
        ["customer_id", "name", "email", "city", "country", "signup_date"],
    )
    products = read_csv_rows(
        products_csv,
        ["product_id", "name", "category", "price", "cost"],
    )
    transactions = read_csv_rows(
        transactions_csv,
        ["transaction_id", "customer_id", "product_id", "quantity", "transaction_date", "total_amount"],
    )
    return customers, products, transactions


def setup_databases():
    print("\n╔" + "=" * 78 + "╗")
    print("║" + " " * 78 + "║")
    print("║" + "DATA WAREHOUSE - LOAD RAW DATA FROM CSV".center(78) + "║")
    print("║" + " " * 78 + "║")
    print("╚" + "=" * 78 + "╝")

    print("\nConnecting to DuckDB...")
    duckdb_db = DuckDBOLAP()

    print("\nSetting up raw schema...")
    duckdb_db.setup()

    customers, products, transactions = load_csv_data()

    print("\nLoading raw CSV data into DuckDB...")
    start = time.time()
    duckdb_db.load_data(customers, products, transactions)
    elapsed = time.time() - start
    print(f"✓ Loaded in {elapsed:.2f}s")

    counts = {
        "customers": duckdb_db.conn.execute("SELECT COUNT(*) FROM customers").fetchone()[0],
        "products": duckdb_db.conn.execute("SELECT COUNT(*) FROM products").fetchone()[0],
        "transactions": duckdb_db.conn.execute("SELECT COUNT(*) FROM transactions").fetchone()[0],
    }

    print("\nRow counts in DuckDB:")
    for table, count in counts.items():
        print(f"  - {table}: {count:,}")

    return duckdb_db

def print_usage():
    print("""
Usage:
  python seed.py setup

Optional environment variables:
  DUCKDB_PATH=/workspace/data/dev.duckdb
  CUSTOMERS_CSV=customers_nonstandard.csv
  PRODUCTS_CSV=products_currency_varied.csv
  TRANSACTIONS_CSV=transactions_currency_varied.csv

Examples:
  python seed.py setup
  CUSTOMERS_CSV=/data/customers_nonstandard.csv PRODUCTS_CSV=/data/products_currency_varied.csv TRANSACTIONS_CSV=/data/transactions_currency_varied.csv python seed.py setup
""")


def main():
    if len(sys.argv) < 2:
        print_usage()
        sys.exit(1)

    command = sys.argv[1].lower()

    if command == "setup":
        duckdb_db = setup_databases()
        duckdb_db.close()

    else:
        print(f"Unknown command: {command}")
        print_usage()
        sys.exit(1)


if __name__ == "__main__":
    main()
