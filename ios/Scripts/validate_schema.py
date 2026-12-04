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
outstanding = connection.execute(
    """SELECT COALESCE(SUM(MAX(o.total_amount_cents-COALESCE(p.paid,0),0)),0)
       FROM orders o
       LEFT JOIN (SELECT order_id,SUM(amount_cents) AS paid FROM payments WHERE status='valide' GROUP BY order_id) p
       ON p.order_id=o.id"""
).fetchone()[0]
assert outstanding == 0, f"Unexpected outstanding balance: {outstanding}"
connection.execute("UPDATE orders SET status='payee' WHERE id=?", (order_id,))
connection.execute(
    "INSERT INTO deliveries(order_id,delivery_method,status,delivered_at) VALUES (?,?,?,?)",
    (order_id, "comptoir", "livre", "2026-12-01T13:00:00Z"),
)
connection.execute("UPDATE part_units SET status='vendu' WHERE id=?", (unit_id,))
connection.execute("UPDATE orders SET status='terminee' WHERE id=?", (order_id,))
order_item_id = connection.execute(
    "SELECT id FROM order_items WHERE order_id=?", (order_id,)
).fetchone()[0]
connection.execute(
    "INSERT INTO returns(order_item_id,reason,condition_on_return,status) VALUES (?,?,?,?)",
    (order_item_id, "Pièce incompatible", "Non montée", "remise_en_stock"),
)
return_id = connection.execute("SELECT id FROM returns WHERE order_item_id=?", (order_item_id,)).fetchone()[0]
connection.execute(
    "INSERT INTO refunds(return_id,amount_cents,refunded_at) VALUES (?,?,?)",
    (return_id, 8900, "2026-12-02T09:00:00Z"),
)
connection.execute("UPDATE part_units SET status='disponible' WHERE id=?", (unit_id,))
connection.execute("UPDATE orders SET status='retourne' WHERE id=?", (order_id,))

supplier_id = connection.execute("SELECT id FROM suppliers WHERE name=?", ("Fournisseur test",)).fetchone()[0]
connection.execute(
    "INSERT INTO supplier_orders(supplier_id,order_number,status,ordered_at) VALUES (?,?,?,?)",
    (supplier_id, "ACH-TEST-001", "commande", "2026-12-01"),
)
supplier_order_id = connection.execute(
    "SELECT id FROM supplier_orders WHERE order_number=?", ("ACH-TEST-001",)
).fetchone()[0]
connection.execute(
    """INSERT INTO supplier_order_items(supplier_order_id,product_id,quantity_ordered,quantity_received,unit_cost_cents)
       VALUES (?,?,2,1,4500)""",
    (supplier_order_id, product_id),
)
supplier_item_id = connection.execute(
    "SELECT id FROM supplier_order_items WHERE supplier_order_id=?", (supplier_order_id,)
).fetchone()[0]
connection.execute(
    """INSERT INTO part_units(public_id,product_id,source_supplier_order_item_id,condition,
                             sale_price_cents,status,location_id)
       VALUES (?,?,?,?,?,'disponible',?)""",
    ("supplier-stock-unit-1", product_id, supplier_item_id, "Neuf", 9900, location_id),
)
supplier_unit_id = connection.execute(
    "SELECT id FROM part_units WHERE public_id=?", ("supplier-stock-unit-1",)
).fetchone()[0]
assert connection.execute(
    "SELECT source_supplier_order_item_id FROM part_units WHERE id=?", (supplier_unit_id,)
).fetchone()[0] == supplier_item_id
connection.execute(
    "INSERT INTO media(storage_path,mime_type,file_size,checksum) VALUES (?,?,?,?)",
    ("Media/test-photo.jpg", "image/jpeg", 1234, "a" * 64),
)
media_id = connection.execute("SELECT id FROM media WHERE storage_path=?", ("Media/test-photo.jpg",)).fetchone()[0]
connection.execute(
    "INSERT INTO media_links(media_id,entity_type,entity_id,purpose) VALUES (?,?,?,?)",
    (media_id, "vehicle", vehicle_id, "Photo"),
)
assert connection.execute(
    "SELECT COUNT(*) FROM media_links WHERE entity_type='vehicle' AND entity_id=?", (vehicle_id,)
).fetchone()[0] == 1

connection.execute("INSERT OR IGNORE INTO vehicle_makes(name) VALUES (?)", ("TestMake",))
make_id = connection.execute("SELECT id FROM vehicle_makes WHERE name=?", ("TestMake",)).fetchone()[0]
connection.execute("INSERT OR IGNORE INTO vehicle_models(make_id,name) VALUES (?,?)", (make_id, "TestModel"))
model_id = connection.execute("SELECT id FROM vehicle_models WHERE make_id=? AND name=?", (make_id, "TestModel")).fetchone()[0]
connection.execute(
    "INSERT INTO vehicle_generations(model_id,name,year_from,year_to) VALUES (?,?,?,?)",
    (model_id, "Phase 1", 2010, 2015),
)
generation_id = connection.execute("SELECT id FROM vehicle_generations WHERE model_id=?", (model_id,)).fetchone()[0]
connection.execute(
    "INSERT INTO engine_variants(generation_id,fuel,engine_code,displacement) VALUES (?,?,?,?)",
    (generation_id, "Diesel", "TEST-D", "1.6"),
)
engine_id = connection.execute("SELECT id FROM engine_variants WHERE generation_id=?", (generation_id,)).fetchone()[0]
connection.execute(
    "INSERT INTO part_compatibilities(product_id,vehicle_generation_id,engine_variant_id,notes) VALUES (?,?,?,?)",
    (product_id, generation_id, engine_id, "Compatibilité de test"),
)
compatibility = connection.execute(
    """SELECT mk.name,md.name,g.name,e.engine_code
       FROM part_compatibilities pc
       JOIN vehicle_generations g ON g.id=pc.vehicle_generation_id
       JOIN vehicle_models md ON md.id=g.model_id
       JOIN vehicle_makes mk ON mk.id=md.make_id
       LEFT JOIN engine_variants e ON e.id=pc.engine_variant_id
       WHERE pc.product_id=?""",
    (product_id,),
).fetchone()
assert compatibility == ("TestMake", "TestModel", "Phase 1", "TEST-D")
search_pattern = "%test%"
search_rows = connection.execute(
    """SELECT 'vehicle',v.id,TRIM(COALESCE(mk.name,'') || ' ' || COALESCE(md.name,'')),
              COALESCE(v.registration, '') || CASE WHEN COALESCE(v.vin,'')='' THEN '' ELSE ' · VIN ' || v.vin END
       FROM vehicles v
       LEFT JOIN vehicle_makes mk ON mk.id=v.make_id
       LEFT JOIN vehicle_models md ON md.id=v.model_id
       WHERE mk.name LIKE ? OR md.name LIKE ? OR v.registration LIKE ? OR v.vin LIKE ?
       UNION ALL
       SELECT 'product',id,name,COALESCE(reference,'') || CASE WHEN COALESCE(brand,'')='' THEN '' ELSE ' · ' || brand END
       FROM part_products WHERE name LIKE ? OR reference LIKE ? OR brand LIKE ?
       UNION ALL
       SELECT 'stock',u.id,p.name,u.public_id FROM part_units u JOIN part_products p ON p.id=u.product_id
       WHERE p.name LIKE ? OR u.public_id LIKE ?
       UNION ALL
       SELECT 'customer',id,name,COALESCE(phone,'') || CASE WHEN COALESCE(email,'')='' THEN '' ELSE ' · ' || email END
       FROM customers WHERE name LIKE ? OR phone LIKE ? OR email LIKE ?
       UNION ALL
       SELECT 'supplier',id,name,COALESCE(phone,'') || CASE WHEN COALESCE(email,'')='' THEN '' ELSE ' · ' || email END
       FROM suppliers WHERE name LIKE ? OR phone LIKE ? OR email LIKE ?
       UNION ALL
       SELECT 'order',id,order_number,status FROM orders WHERE order_number LIKE ?
       UNION ALL
       SELECT 'supplier_order',id,order_number,status FROM supplier_orders WHERE order_number LIKE ?
       LIMIT 100""",
    [search_pattern] * 17,
).fetchall()
assert search_rows, "Cross-module search should find test records"
assert connection.execute("PRAGMA foreign_key_check").fetchall() == []
print(f"SQLite schema OK: {len(tables)} tables; vehicles, purchases, suppliers, customers, catalogue, stock, movements, wrecks, dismantling, orders, unique reservation, payments, delivery, returns, refunds, supplier provenance media links and vehicle/engine compatibility; foreign keys OK.")
