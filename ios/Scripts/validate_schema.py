#!/usr/bin/env python3
"""Smoke-test the bundled SQLite schema without requiring Xcode."""
from pathlib import Path
import sqlite3

schema = Path(__file__).resolve().parents[1] / "Resources" / "schema.sql"
connection = sqlite3.connect(":memory:")
connection.execute("PRAGMA foreign_keys = ON")
connection.executescript(schema.read_text(encoding="utf-8"))

tables = {
    row[0] for row in connection.execute(
        "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%'"
    )
}
assert len(tables) >= 30, f"Expected the V1 business tables, found {len(tables)}"
assert {"vehicles", "vehicle_makes", "vehicle_models", "part_products",
        "part_units", "orders", "customers", "payments", "backup_history"} <= tables

connection.execute("INSERT INTO vehicle_makes(name) VALUES (?)", ("TestMake",))
make_id = connection.execute("SELECT id FROM vehicle_makes WHERE name=?", ("TestMake",)).fetchone()[0]
connection.execute("INSERT INTO vehicle_models(make_id,name) VALUES (?,?)", (make_id, "TestModel"))
model_id = connection.execute("SELECT id FROM vehicle_models WHERE make_id=? AND name=?", (make_id, "TestModel")).fetchone()[0]
connection.execute(
    """INSERT INTO vehicles(public_id,make_id,model_id,year,registration,status)
       VALUES (?,?,?,?,?,?)""",
    ("test-vehicle-1", make_id, model_id, 2015, "AB-123-CD", "en_stock"),
)
assert connection.execute("SELECT COUNT(*) FROM vehicles").fetchone()[0] == 1

# Exercise the local supplier, customer and vehicle-purchase relationships.
connection.execute(
    "INSERT INTO suppliers(name,contact_name,email) VALUES (?,?,?)",
    ("Fournisseur test", "Contact", "contact@example.test"),
)
connection.execute(
    "INSERT INTO customers(name,email,phone) VALUES (?,?,?)",
    ("Client test", "client@example.test", "0600000000"),
)
vehicle_id = connection.execute("SELECT id FROM vehicles WHERE public_id=?", ("test-vehicle-1",)).fetchone()[0]
connection.execute(
    """INSERT INTO vehicle_purchases(vehicle_id,seller_name,purchase_date,purchase_price_cents,
                                     transport_cost_cents,other_costs_cents)
       VALUES (?,?,?,?,?,?)""",
    (vehicle_id, "Vendeur test", "2026-12-01", 125000, 15000, 5000),
)
total = connection.execute(
    "SELECT purchase_price_cents + transport_cost_cents + other_costs_cents FROM vehicle_purchases WHERE vehicle_id=?",
    (vehicle_id,),
).fetchone()[0]
assert total == 145000, f"Unexpected acquisition cost total: {total}"
assert connection.execute("PRAGMA foreign_key_check").fetchall() == []
print(f"SQLite schema OK: {len(tables)} tables; vehicle, purchase, supplier and customer inserts; foreign keys OK.")
