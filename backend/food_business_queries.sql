-- ============================================================
-- Food Business: handy SQL (run in pgAdmin Query Tool or psql)
-- Replace  you@shop.com  with the email of YOUR food business account.
-- ============================================================

-- 1) CHECK that your account and documents were saved
SELECT u.id, u.email, u.account_type, u.status, o.name, o.registration_no
FROM users u LEFT JOIN organisations o ON o.user_id = u.id
WHERE lower(u.email) = lower('you@shop.com');

SELECT doc_type, file_name, file_path, status
FROM verification_documents
WHERE user_id = (SELECT id FROM users WHERE lower(email) = lower('you@shop.com'));

-- 2) APPROVE the account (only needed when REQUIRE_APPROVAL=true in .env)
UPDATE users SET status = 'approved' WHERE lower(email) = lower('you@shop.com');

-- 3) ADD sample stock to YOUR account (a new account starts with no items)
INSERT INTO inventory_items (owner_id, name, quantity, unit, expiry_date, price, image_url)
SELECT u.id, v.name, v.qty, v.unit, CURRENT_DATE + v.days, v.price, v.img
FROM users u
CROSS JOIN (VALUES
  ('Sliced Bread',     50, 'packs',   2, 3.40, 'bread.jpg'),
  ('Fresh Milk',       30, 'bottles', 1, 3.40, 'milk.jpg'),
  ('Yogurt',           75, 'packs',   3, 3.40, 'yogurt.jpg'),
  ('Chicken Sandwich', 40, 'packs',   1, 3.40, 'sandwich.jpg'),
  ('Rice',             40, 'packs',   2, 3.40, 'rice.jpg'),
  ('Layer cake',       40, 'packs',   2, 3.40, 'cake.jpg')
) AS v(name, qty, unit, days, price, img)
WHERE lower(u.email) = lower('you@shop.com');

-- 4) ADD sample donation requests from the demo charity for YOUR items
INSERT INTO donation_requests (item_id, charity_id, quantity)
SELECT i.id, c.id, 10
FROM inventory_items i
JOIN users c ON c.email = 'charity@demo.com'
WHERE i.owner_id = (SELECT id FROM users WHERE lower(email) = lower('you@shop.com'))
  AND i.name IN ('Sliced Bread', 'Rice', 'Layer cake');

-- 5) THE QUERIES BEHIND EACH SCREEN (the backend runs these for you)
-- Sell screen: my items with the discounted price
SELECT name, quantity, unit, expiry_date, price, discount_percent, discounted_price
FROM inventory_items
WHERE owner_id = (SELECT id FROM users WHERE lower(email) = lower('you@shop.com'))
  AND quantity > 0
ORDER BY expiry_date;

-- Donate screen: pending charity requests for my items
SELECT r.id, i.name, org.name AS charity, r.quantity, r.status
FROM donation_requests r
JOIN inventory_items i ON i.id = r.item_id
LEFT JOIN organisations org ON org.user_id = r.charity_id
WHERE i.owner_id = (SELECT id FROM users WHERE lower(email) = lower('you@shop.com'))
  AND r.status = 'pending'
ORDER BY r.id;

-- Saved reports ("Generate report" history)
SELECT id, generated_at, data->>'item_count' AS items,
       data->>'total_discounted_value' AS total_after_discount
FROM reports
WHERE owner_id = (SELECT id FROM users WHERE lower(email) = lower('you@shop.com'))
ORDER BY generated_at DESC;
