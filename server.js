const express = require('express');
const cors = require('cors');
const helmet = require('helmet');
const rateLimit = require('express-rate-limit');
const Database = require('better-sqlite3');
const jwt = require('jsonwebtoken');
const bcrypt = require('bcryptjs');
const fs = require('fs');
const path = require('path');

require('dotenv').config();

const app = express();
const PORT = process.env.PORT || 3000;
const JWT_SECRET = process.env.JWT_SECRET || 'changez-moi-en-production';

// Initialisation base SQLite
const db = new Database(path.join(__dirname, 'database.sqlite'));

// Lecture et exécution du schéma SQL
const schema = fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8');
db.exec(schema);

// Middlewares
app.use(helmet());
app.use(cors());
app.use(express.json());
app.use(rateLimit({ windowMs: 15 * 60 * 1000, max: 100 }));

// Middleware auth JWT
function authenticateToken(req, res, next) {
  const authHeader = req.headers['authorization'];
  const token = authHeader && authHeader.split(' ')[1];
  if (!token) return res.sendStatus(401);
  jwt.verify(token, JWT_SECRET, (err, user) => {
    if (err) return res.sendStatus(403);
    req.user = user;
    next();
  });
}

// Middleware admin uniquement
function requiraAdmin(req, res, next) {
  if (!req.user || req.user.role !== 'admin') {
    return res.status(403).json({ error: 'Accès réservé aux administrateurs' });
  }
  next();
}

// ==================== AUTH ====================

app.post('/api/auth/register', (req, res) => {
  const { display_name, role = 'client', pin_hash } = req.body;
  if (!display_name) return res.status(400).json({ error: 'display_name requis' });
  try {
    const stmt = db.prepare('INSERT INTO users (display_name, role, pin_hash) VALUES (?, ?, ?)');
    const info = stmt.run(display_name, role, pin_hash || null);
    const token = jwt.sign({ id: info.lastInsertRowid, display_name, role }, JWT_SECRET, { expiresIn: '24h' });
    res.json({ token, user: { id: info.lastInsertRowid, display_name, role } });
  } catch (e) {
    res.status(400).json({ error: e.message });
  }
});

app.post('/api/auth/login', (req, res) => {
  const { display_name } = req.body;
  if (!display_name) return res.status(400).json({ error: 'display_name requis' });
  const row = db.prepare('SELECT * FROM users WHERE display_name = ?').get(display_name);
  if (!row) return res.status(401).json({ error: 'Utilisateur introuvable' });
  const token = jwt.sign({ id: row.id, display_name: row.display_name, role: row.role }, JWT_SECRET, { expiresIn: '24h' });
  res.json({ token, user: { id: row.id, display_name: row.display_name, role: row.role } });
});

app.get('/api/auth/me', authenticateToken, (req, res) => {
  res.json({ user: { id: req.user.id, display_name: req.user.display_name, role: req.user.role } });
});

// ==================== VÉHICULES ====================

app.get('/api/vehicules', (req, res) => {
  const rows = db.prepare('SELECT * FROM vehicules ORDER BY created_at DESC').all();
  res.json(rows);
});

app.get('/api/vehicules/:id', (req, res) => {
  const row = db.prepare('SELECT * FROM vehicules WHERE id = ?').get(req.params.id);
  if (!row) return res.status(404).json({ error: 'Véhicule introuvable' });
  res.json(row);
});

app.post('/api/vehicules', authenticateToken, requireAdmin, (req, res) => {
  const { public_id, vin, make_id, model_id, generation_id, year, mileage, fuel, registration, status, notes } = req.body;
  try {
    const stmt = db.prepare(`INSERT INTO vehicules (public_id, vin, make_id, model_id, generation_id, year, mileage, fuel, registration, status, notes)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`);
    const info = stmt.run(public_id, vin, make_id, model_id, generation_id, year, mileage, fuel, registration, status || 'en_stock', notes || null);
    res.status(201).json({ id: info.lastInsertRowid });
  } catch (e) {
    res.status(400).json({ error: e.message });
  }
});

app.put('/api/vehicules/:id', authenticateToken, requireAdmin, (req, res) => {
  const { status, notes, mileage } = req.body;
  try {
    db.prepare(`UPDATE vehicules SET status = COALESCE(?, status), notes = COALESCE(?, notes), mileage = COALESCE(?, mileage), updated_at = datetime('now') WHERE id = ?`)
      .run(status, notes, mileage, req.params.id);
    res.json({ ok: true });
  } catch (e) {
    res.status(400).json({ error: e.message });
  }
});

app.delete('/api/vehicules/:id', authenticateToken, requireAdmin, (req, res) => {
  db.prepare('DELETE FROM vehicules WHERE id = ?').run(req.params.id);
  res.json({ ok: true });
});

// ==================== PIÈCES / STOCK ====================

app.get('/api/pieces', (req, res) => {
  const rows = db.prepare('SELECT * FROM stock_locations ORDER BY code').all();
  res.json(rows);
});

app.get('/api/categories', (req, res) => {
  const rows = db.prepare('SELECT * FROM categories ORDER BY name').all();
  res.json(rows);
});

// ==================== UTILISATEURS (admin) ====================

app.get('/api/users', authenticateToken, requireAdmin, (req, res) => {
  const rows = db.prepare('SELECT id, display_name, role, is_active, created_at FROM users ORDER BY id').all();
  res.json(rows);
});

// ==================== STATIC ====================

app.use(express.static(__dirname));

app.get('*', (req, res) => {
  res.sendFile(path.join(__dirname, 'index.html'));
});

// Démarrage
app.listen(PORT, () => {
  console.log(`Serveur prototype-car sur http://localhost:${PORT}`);
});

module.exports = app;