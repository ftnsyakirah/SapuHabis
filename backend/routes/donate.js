// Donate screen: charity requests + "Confirm donation"
const express = require('express');
const db = require('../db');
const router = express.Router();

// GET /api/donate/requests -> pending requests list
router.get('/requests', async (req, res, next) => {
  try {
    const [rows] = await db.query(
      `SELECT r.id, r.charity_name, r.quantity, r.status,
              i.id AS item_id, i.name, i.image_url, i.unit
       FROM donation_requests r
       JOIN inventory_items i ON i.id = r.item_id
       WHERE r.status = 'pending'
       ORDER BY r.id ASC`
    );
    res.json(rows);
  } catch (err) {
    next(err);
  }
});

// POST /api/donate/requests/:id/confirm
// Deducts stock and marks the request as confirmed (one atomic transaction)
router.post('/requests/:id/confirm', async (req, res, next) => {
  const id = Number(req.params.id);
  if (!Number.isInteger(id)) {
    return res.status(400).json({ error: 'Invalid request id' });
  }

  const conn = await db.getConnection();
  try {
    await conn.beginTransaction();

    const [[request]] = await conn.query(
      `SELECT id, item_id, quantity FROM donation_requests
       WHERE id = ? AND status = 'pending' FOR UPDATE`,
      [id]
    );
    if (!request) {
      await conn.rollback();
      return res.status(404).json({ error: 'Pending request not found' });
    }

    const [[item]] = await conn.query(
      'SELECT id, quantity FROM inventory_items WHERE id = ? FOR UPDATE',
      [request.item_id]
    );
    if (!item || item.quantity < request.quantity) {
      await conn.rollback();
      return res.status(400).json({ error: 'Not enough stock to donate' });
    }

    await conn.query(
      'UPDATE inventory_items SET quantity = quantity - ? WHERE id = ?',
      [request.quantity, item.id]
    );
    await conn.query(
      `UPDATE donation_requests SET status = 'confirmed', confirmed_at = NOW() WHERE id = ?`,
      [id]
    );

    await conn.commit();
    res.json({ message: 'Donation confirmed', request_id: id });
  } catch (err) {
    await conn.rollback();
    next(err);
  } finally {
    conn.release();
  }
});

module.exports = router;