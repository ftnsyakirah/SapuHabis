// Inventory screen: overview of stock
const express = require('express');
const db = require('../db');
const router = express.Router();

// GET /api/inventory  -> all items in stock
router.get('/', async (req, res, next) => {
  try {
    const [rows] = await db.query(
      `SELECT id, name, quantity, unit, expiry_date, price, discount_percent, image_url
       FROM inventory_items
       WHERE quantity > 0
       ORDER BY expiry_date ASC`
    );
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

// GET /api/inventory/summary -> quick counts for the screen / dashboard
router.get('/summary', async (req, res, next) => {
  try {
    const [[stock]] = await db.query(
      `SELECT COUNT(*) AS total_items, COALESCE(SUM(quantity),0) AS total_units
       FROM inventory_items WHERE quantity > 0`
    );
    const [[donate]] = await db.query(
      `SELECT COUNT(*) AS pending_requests
       FROM donation_requests WHERE status = 'pending'`
    );
    res.json({ ...stock, ...donate });
  } catch (err) {
    next(err);
  }
});

module.exports = router;