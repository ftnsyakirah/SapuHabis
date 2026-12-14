// Sell screen: set discounts + generate report
const express = require('express');
const db = require('../db');
const router = express.Router();

const ITEM_SELECT = `
  SELECT id, name, quantity, unit, expiry_date, image_url,
         price                                   AS original_price,
         discount_percent,
         ROUND(price * (1 - discount_percent / 100), 2) AS discounted_price
  FROM inventory_items`;

// GET /api/sell/items -> list shown on the Sell screen
router.get('/items', async (req, res, next) => {
  try {
    const [rows] = await db.query(
      `${ITEM_SELECT} WHERE quantity > 0 ORDER BY expiry_date ASC`
    );
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

// PUT /api/sell/items/:id/discount   body: { "percent": 10 }
// ("Add discount" button + percentage dropdown)
router.put('/items/:id/discount', async (req, res, next) => {
  try {
    const id = Number(req.params.id);
    const percent = Number(req.body.percent);

    if (!Number.isInteger(id)) {
      return res.status(400).json({ error: 'Invalid item id' });
    }
    if (!Number.isInteger(percent) || percent < 0 || percent > 100) {
      return res.status(400).json({ error: 'percent must be an integer from 0 to 100' });
    }

    const [result] = await db.query(
      'UPDATE inventory_items SET discount_percent = ? WHERE id = ?',
      [percent, id]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ error: 'Item not found' });
    }

    const [[item]] = await db.query(`${ITEM_SELECT} WHERE id = ?`, [id]);
    res.json(item);
  } catch (err) {
    next(err);
  }
});

// GET /api/sell/report -> "Generate report" button
router.get('/report', async (req, res, next) => {
  try {
    const [items] = await db.query(
      `${ITEM_SELECT} WHERE discount_percent > 0 AND quantity > 0 ORDER BY name ASC`
    );

    const totals = items.reduce(
      (acc, it) => {
        acc.original_value += Number(it.original_price) * it.quantity;
        acc.discounted_value += Number(it.discounted_price) * it.quantity;
        return acc;
      },
      { original_value: 0, discounted_value: 0 }
    );

    res.json({
      generated_at: new Date().toISOString(),
      item_count: items.length,
      total_original_value: Number(totals.original_value.toFixed(2)),
      total_discounted_value: Number(totals.discounted_value.toFixed(2)),
      items,
    });
  } catch (err) {
    next(err);
  }
});

module.exports = router;