'use strict';

const express = require('express');
const db = require('../db');

const router = express.Router();

// GET /api/charity/inventory
// Retrieve Food Business inventory for Food Charity
router.get('/', async (req, res, next) => {
  try {
    const result = await db.query(`
      SELECT
        i.id,
        i.owner_id,
        i.name AS food_name,
        o.name AS business_name,
        i.quantity,
        i.unit,
        i.expiry_date,
        i.price,
        i.discount_percent,
        i.discounted_price,
        i.image_url,

        CASE
          WHEN i.expiry_date < CURRENT_DATE
            THEN 'expired'

          WHEN i.quantity <= 0
            THEN 'sold_out'

          WHEN i.expiry_date <= CURRENT_DATE + 1
            THEN 'expiring_soon'

          ELSE 'available'
        END AS status

      FROM public.inventory_items i

      JOIN public.organisations o
        ON i.owner_id = o.user_id

      ORDER BY i.expiry_date ASC, i.id ASC
    `);

    res.json(result.rows);

  } catch (err) {
    next(err);
  }
});

module.exports = router;