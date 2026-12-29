-- Demo data (password for both users: demo1234).  Run AFTER schema.sql.
INSERT INTO users (email, password_hash, account_type, status) VALUES
 ('food@demo.com',    '$2b$10$Xa3pN1LXhDQ1CP.AYJHmSOygInnNY.owOcjSefWt1sWtBHqJop9X.', 'food_business', 'approved'),
 ('charity@demo.com', '$2b$10$Xa3pN1LXhDQ1CP.AYJHmSOygInnNY.owOcjSefWt1sWtBHqJop9X.', 'charity',       'approved');

INSERT INTO organisations (user_id, name, registration_no, business_type, address, contact_person, phone) VALUES
 (1, 'Demo Food Business', '202301012345', 'Bakery',   'Johor Bahru, Johor',  'Aminah', '0123456789'),
 (2, 'Demo Charity',       'PPM-001-01-0001', 'Food bank', 'Skudai, Johor',   'Rahim',  '0134567890');

INSERT INTO inventory_items (owner_id, name, quantity, unit, expiry_date, price, image_url) VALUES
 (1, 'Sliced Bread',     50, 'packs',   '2025-10-12', 3.40, 'bread.jpg'),
 (1, 'Fresh Milk',       30, 'bottles', '2025-10-11', 3.40, 'milk.jpg'),
 (1, 'Yogurt',           75, 'packs',   '2025-10-14', 3.40, 'yogurt.jpg'),
 (1, 'Chicken Sandwich', 40, 'packs',   '2025-10-13', 3.40, 'sandwich.jpg'),
 (1, 'Rice',             40, 'packs',   '2025-10-13', 3.40, 'rice.jpg'),
 (1, 'Juice box',        40, 'packs',   '2025-10-13', 3.40, 'juice.jpg'),
 (1, 'Snack',            40, 'packs',   '2025-10-13', 3.40, 'snack.jpg'),
 (1, 'Layer cake',       40, 'packs',   '2025-10-13', 3.40, 'cake.jpg');

INSERT INTO donation_requests (item_id, charity_id, quantity) VALUES
 (1, 2, 30), (5, 2, 30), (6, 2, 30), (7, 2, 30), (8, 2, 30);
