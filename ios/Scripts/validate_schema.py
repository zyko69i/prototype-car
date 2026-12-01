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
assert connection.execute("PRAGMA foreign_key_check").fetchall() == []
print(f"SQLite schema OK: {len(tables)} tables; vehicle insert and foreign keys OK.")
