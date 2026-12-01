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

category_id = connection.execute("SELECT id FROM categories WHERE name=?", ("Moteur",)).fetchone()[0]
connection.execute(
    "INSERT INTO part_products(name,category_id,brand,reference) VALUES (?,?,?,?)",
    ("Moteur test", category_id, "TestBrand", "MTR-001"),
)
product_id = connection.execute("SELECT id FROM part_products WHERE reference=?", ("MTR-001",)).fetchone()[0]
location_id = connection.execute("SELECT id FROM stock_locations WHERE code=?", ("A1",)).fetchone()[0]
connection.execute(
    """INSERT INTO part_units(public_id,product_id,source_vehicle_id,condition,sale_price_cents,status,location_id)
       VALUES (?,?,?,?,?,'disponible',?)""",
    ("test-part-unit-1", product_id, vehicle_id, "Occasion", 8900, location_id),
)
unit_id = connection.execute("SELECT id FROM part_units WHERE public_id=?", ("test-part-unit-1",)).fetchone()[0]
connection.execute(
    """INSERT INTO stock_movements(part_unit_id,from_location_id,to_location_id,movement_type,reason)
       VALUES (?,NULL,?,'entree','Test initial')""",
    (unit_id, location_id),
)
assert connection.execute(
    "SELECT source_vehicle_id FROM part_units WHERE id=?", (unit_id,)
).fetchone()[0] == vehicle_id
columns = {row[1] for row in connection.execute("PRAGMA table_info(part_units)")}
assert "source_supplier_order_item_id" in columns

connection.execute(
    "INSERT INTO wrecks(vehicle_id,status,notes) VALUES (?,'a_traiter','Dossier de test')",
    (vehicle_id,),
)
wreck_id = connection.execute("SELECT id FROM wrecks WHERE vehicle_id=?", (vehicle_id,)).fetchone()[0]
connection.execute(
    """INSERT INTO dismantling_operations(wreck_id,operation_type,description,performed_at)
       VALUES (?,?,?,?)""",
    (wreck_id, "Démontage", "Dépose du moteur", "2026-12-01T10:00:00Z"),
)
assert connection.execute(
    "SELECT COUNT(*) FROM dismantling_operations WHERE wreck_id=?", (wreck_id,)
).fetchone()[0] == 1

customer_id = connection.execute("SELECT id FROM customers WHERE name=?", ("Client test",)).fetchone()[0]
connection.execute(
    "INSERT INTO orders(order_number,customer_id,status,total_amount_cents) VALUES (?,?,?,?)",
    ("VTE-TEST-001", customer_id, "a_preparer", 8900),
)
order_id = connection.execute("SELECT id FROM orders WHERE order_number=?", ("VTE-TEST-001",)).fetchone()[0]
connection.execute(
    """INSERT INTO order_items(order_id,part_unit_id,description,quantity,unit_price_cents,discount_cents)
       VALUES (?,?,?,1,?,0)""",
    (order_id, unit_id, "Moteur test", 8900),
)
reserved = connection.execute(
    "UPDATE part_units SET status='reserve' WHERE id=? AND status='disponible'", (unit_id,)
)
assert reserved.rowcount == 1
second_reservation = connection.execute(
    "UPDATE part_units SET status='reserve' WHERE id=? AND status='disponible'", (unit_id,)
)
assert second_reservation.rowcount == 0, "A stock unit must not be reserved twice"
connection.execute(
    "INSERT INTO payments(order_id,amount_cents,payment_method,paid_at,status) VALUES (?,?,?,?,?)",
    (order_id, 3000, "Carte bancaire", "2026-12-01T12:00:00Z", "valide"),
)
connection.execute(
    "INSERT INTO payments(order_id,amount_cents,payment_method,paid_at,status) VALUES (?,?,?,?,?)",
    (order_id, 5900, "Espèces", "2026-12-01T12:05:00Z", "valide"),
)
paid = connection.execute(
    "SELECT SUM(amount_cents) FROM payments WHERE order_id=? AND status='valide'", (order_id,)
).fetchone()[0]
assert paid == 8900, f"Unexpected collected total: {paid}"
assert connection.execute("PRAGMA foreign_key_check").fetchall() == []
print(f"SQLite schema OK: {len(tables)} tables; vehicles, purchases, suppliers, customers, catalogue, stock, movements, wrecks, dismantling, orders, unique reservation and partial/full payments; foreign keys OK.")
