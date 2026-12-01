-- Copie du schéma relationnel V1 partagé avec le prototype web.
-- Le fichier est embarqué dans l'application iOS et exécuté à la première ouverture.
-- Magasin Pièces Auto — schéma SQLite V1
-- Montants en centimes. Les données de démonstration sont volontairement séparées.
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS roles (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS users (
  id INTEGER PRIMARY KEY,
  display_name TEXT NOT NULL,
  role_id INTEGER REFERENCES roles(id),
  pin_hash TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS vehicle_makes (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS vehicle_models (
  id INTEGER PRIMARY KEY,
  make_id INTEGER NOT NULL REFERENCES vehicle_makes(id),
  name TEXT NOT NULL,
  UNIQUE(make_id,name)
);
CREATE TABLE IF NOT EXISTS vehicle_generations (
  id INTEGER PRIMARY KEY,
  model_id INTEGER NOT NULL REFERENCES vehicle_models(id),
  name TEXT NOT NULL,
  year_from INTEGER,
  year_to INTEGER,
  CHECK(year_to IS NULL OR year_from IS NULL OR year_to >= year_from)
);
CREATE TABLE IF NOT EXISTS engine_variants (
  id INTEGER PRIMARY KEY,
  generation_id INTEGER NOT NULL REFERENCES vehicle_generations(id),
  fuel TEXT,
  engine_code TEXT,
  displacement TEXT
);

CREATE TABLE IF NOT EXISTS vehicles (
  id INTEGER PRIMARY KEY,
  public_id TEXT NOT NULL UNIQUE,
  vin TEXT UNIQUE,
  make_id INTEGER REFERENCES vehicle_makes(id),
  model_id INTEGER REFERENCES vehicle_models(id),
  generation_id INTEGER REFERENCES vehicle_generations(id),
  year INTEGER,
  mileage INTEGER CHECK(mileage IS NULL OR mileage >= 0),
  fuel TEXT,
  registration TEXT,
  status TEXT NOT NULL DEFAULT 'en_stock' CHECK(status IN ('en_stock','a_demonter','en_cours_demontage','demonte','termine','evacue')),
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS vehicle_purchases (
  id INTEGER PRIMARY KEY,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id),
  seller_name TEXT,
  purchase_date TEXT,
  purchase_price_cents INTEGER NOT NULL DEFAULT 0 CHECK(purchase_price_cents >= 0),
  transport_cost_cents INTEGER NOT NULL DEFAULT 0 CHECK(transport_cost_cents >= 0),
  other_costs_cents INTEGER NOT NULL DEFAULT 0 CHECK(other_costs_cents >= 0),
  document_id INTEGER,
  notes TEXT
);
CREATE TABLE IF NOT EXISTS vehicle_status_history (
  id INTEGER PRIMARY KEY,
  vehicle_id INTEGER NOT NULL REFERENCES vehicles(id),
  old_status TEXT,
  new_status TEXT NOT NULL,
  reason TEXT,
  user_id INTEGER REFERENCES users(id),
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

CREATE TABLE IF NOT EXISTS wrecks (
  id INTEGER PRIMARY KEY,
  vehicle_id INTEGER NOT NULL UNIQUE REFERENCES vehicles(id),
  status TEXT NOT NULL DEFAULT 'ouvert',
  opened_at TEXT NOT NULL DEFAULT (datetime('now')),
  closed_at TEXT,
  notes TEXT
);
CREATE TABLE IF NOT EXISTS dismantling_operations (
  id INTEGER PRIMARY KEY,
  wreck_id INTEGER NOT NULL REFERENCES wrecks(id),
  operation_type TEXT NOT NULL,
  description TEXT,
  performed_at TEXT,
  user_id INTEGER REFERENCES users(id)
);

CREATE TABLE IF NOT EXISTS categories (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS stock_locations (
  id INTEGER PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  name TEXT NOT NULL,
  description TEXT
);
CREATE TABLE IF NOT EXISTS part_products (
  id INTEGER PRIMARY KEY,
  sku TEXT UNIQUE,
  name TEXT NOT NULL,
  category_id INTEGER REFERENCES categories(id),
  brand TEXT,
  reference TEXT,
  description TEXT
);
CREATE TABLE IF NOT EXISTS part_units (
  id INTEGER PRIMARY KEY,
  public_id TEXT NOT NULL UNIQUE,
  product_id INTEGER NOT NULL REFERENCES part_products(id),
  source_vehicle_id INTEGER REFERENCES vehicles(id),
  source_supplier_order_item_id INTEGER REFERENCES supplier_order_items(id),
  condition TEXT,
  sale_price_cents INTEGER NOT NULL DEFAULT 0 CHECK(sale_price_cents >= 0),
  status TEXT NOT NULL DEFAULT 'disponible' CHECK(status IN ('disponible','reserve','preparation','vendu','retourne','retire')),
  location_id INTEGER REFERENCES stock_locations(id),
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS part_compatibilities (
  id INTEGER PRIMARY KEY,
  product_id INTEGER NOT NULL REFERENCES part_products(id),
  vehicle_generation_id INTEGER REFERENCES vehicle_generations(id),
  engine_variant_id INTEGER REFERENCES engine_variants(id),
  notes TEXT,
  UNIQUE(product_id,vehicle_generation_id,engine_variant_id)
);
CREATE TABLE IF NOT EXISTS stock_movements (
  id INTEGER PRIMARY KEY,
  part_unit_id INTEGER NOT NULL REFERENCES part_units(id),
  from_location_id INTEGER REFERENCES stock_locations(id),
  to_location_id INTEGER REFERENCES stock_locations(id),
  movement_type TEXT NOT NULL,
  reason TEXT,
  user_id INTEGER REFERENCES users(id),
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS dismantling_parts (
  id INTEGER PRIMARY KEY,
  operation_id INTEGER NOT NULL REFERENCES dismantling_operations(id),
  part_unit_id INTEGER NOT NULL REFERENCES part_units(id),
  notes TEXT,
  UNIQUE(operation_id,part_unit_id)
);

CREATE TABLE IF NOT EXISTS customers (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  email TEXT,
  phone TEXT,
  billing_address TEXT,
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS suppliers (
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  contact_name TEXT,
  email TEXT,
  phone TEXT,
  address TEXT,
  notes TEXT
);
CREATE TABLE IF NOT EXISTS supplier_orders (
  id INTEGER PRIMARY KEY,
  supplier_id INTEGER NOT NULL REFERENCES suppliers(id),
  order_number TEXT NOT NULL UNIQUE,
  status TEXT NOT NULL DEFAULT 'brouillon',
  ordered_at TEXT,
  received_at TEXT
);
CREATE TABLE IF NOT EXISTS supplier_order_items (
  id INTEGER PRIMARY KEY,
  supplier_order_id INTEGER NOT NULL REFERENCES supplier_orders(id),
  product_id INTEGER NOT NULL REFERENCES part_products(id),
  quantity_ordered INTEGER NOT NULL CHECK(quantity_ordered > 0),
  quantity_received INTEGER NOT NULL DEFAULT 0 CHECK(quantity_received >= 0),
  unit_cost_cents INTEGER NOT NULL DEFAULT 0 CHECK(unit_cost_cents >= 0)
);

CREATE TABLE IF NOT EXISTS orders (
  id INTEGER PRIMARY KEY,
  order_number TEXT NOT NULL UNIQUE,
  customer_id INTEGER REFERENCES customers(id),
  status TEXT NOT NULL DEFAULT 'brouillon',
  order_date TEXT NOT NULL DEFAULT (datetime('now')),
  total_amount_cents INTEGER NOT NULL DEFAULT 0 CHECK(total_amount_cents >= 0),
  notes TEXT
);
CREATE TABLE IF NOT EXISTS order_items (
  id INTEGER PRIMARY KEY,
  order_id INTEGER NOT NULL REFERENCES orders(id),
  part_unit_id INTEGER REFERENCES part_units(id),
  description TEXT NOT NULL,
  quantity INTEGER NOT NULL DEFAULT 1 CHECK(quantity > 0),
  unit_price_cents INTEGER NOT NULL CHECK(unit_price_cents >= 0),
  discount_cents INTEGER NOT NULL DEFAULT 0 CHECK(discount_cents >= 0)
);
CREATE TABLE IF NOT EXISTS payments (
  id INTEGER PRIMARY KEY,
  order_id INTEGER NOT NULL REFERENCES orders(id),
  amount_cents INTEGER NOT NULL CHECK(amount_cents > 0),
  payment_method TEXT NOT NULL,
  paid_at TEXT,
  reference TEXT,
  status TEXT NOT NULL DEFAULT 'valide'
);
CREATE TABLE IF NOT EXISTS deliveries (
  id INTEGER PRIMARY KEY,
  order_id INTEGER NOT NULL REFERENCES orders(id),
  delivery_method TEXT,
  tracking_number TEXT,
  status TEXT NOT NULL DEFAULT 'a_preparer',
  dispatched_at TEXT,
  delivered_at TEXT
);
CREATE TABLE IF NOT EXISTS returns (
  id INTEGER PRIMARY KEY,
  order_item_id INTEGER NOT NULL REFERENCES order_items(id),
  reason TEXT NOT NULL,
  condition_on_return TEXT,
  status TEXT NOT NULL DEFAULT 'demande',
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS refunds (
  id INTEGER PRIMARY KEY,
  return_id INTEGER NOT NULL REFERENCES returns(id),
  amount_cents INTEGER NOT NULL CHECK(amount_cents >= 0),
  refunded_at TEXT,
  payment_reference TEXT
);

CREATE TABLE IF NOT EXISTS media (
  id INTEGER PRIMARY KEY,
  storage_path TEXT NOT NULL UNIQUE,
  mime_type TEXT NOT NULL,
  file_size INTEGER CHECK(file_size IS NULL OR file_size >= 0),
  checksum TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS media_links (
  id INTEGER PRIMARY KEY,
  media_id INTEGER NOT NULL REFERENCES media(id),
  entity_type TEXT NOT NULL,
  entity_id INTEGER NOT NULL,
  purpose TEXT
);
CREATE TABLE IF NOT EXISTS audit_logs (
  id INTEGER PRIMARY KEY,
  user_id INTEGER REFERENCES users(id),
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT,
  before_json TEXT,
  after_json TEXT,
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS price_history (
  id INTEGER PRIMARY KEY,
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  old_price_cents INTEGER,
  new_price_cents INTEGER,
  reason TEXT,
  user_id INTEGER REFERENCES users(id),
  created_at TEXT NOT NULL DEFAULT (datetime('now'))
);
CREATE TABLE IF NOT EXISTS backup_history (
  id INTEGER PRIMARY KEY,
  filename TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  size_bytes INTEGER,
  checksum TEXT,
  status TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS restore_history (
  id INTEGER PRIMARY KEY,
  source_name TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  status TEXT NOT NULL,
  details TEXT
);
CREATE TABLE IF NOT EXISTS reset_history (
  id INTEGER PRIMARY KEY,
  scope TEXT NOT NULL,
  created_at TEXT NOT NULL DEFAULT (datetime('now')),
  user_id INTEGER REFERENCES users(id),
  backup_id INTEGER REFERENCES backup_history(id),
  confirmation_text TEXT NOT NULL,
  status TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_vehicles_status ON vehicles(status);
CREATE INDEX IF NOT EXISTS idx_part_units_status ON part_units(status);
CREATE INDEX IF NOT EXISTS idx_part_units_product ON part_units(product_id);
CREATE INDEX IF NOT EXISTS idx_orders_customer ON orders(customer_id);
CREATE INDEX IF NOT EXISTS idx_orders_date ON orders(order_date);
CREATE INDEX IF NOT EXISTS idx_movements_unit_date ON stock_movements(part_unit_id,created_at);
CREATE INDEX IF NOT EXISTS idx_audit_entity ON audit_logs(entity_type,entity_id,created_at);

-- Référentiels de démonstration uniquement ; aucun client ni stock réel.
INSERT OR IGNORE INTO roles(name) VALUES ('admin'),('gestionnaire'),('lecture');
INSERT OR IGNORE INTO vehicle_makes(name) VALUES ('Renault'),('Peugeot'),('Citroën');
INSERT OR IGNORE INTO categories(name) VALUES ('Moteur'),('Transmission'),('Carrosserie');
INSERT OR IGNORE INTO stock_locations(code,name) VALUES ('A1','Allée A - Étagère 1');
