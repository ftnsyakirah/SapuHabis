-- ============================================================
-- SapuHabis! database (PostgreSQL 12+)
-- Run once on an empty database:  psql -U postgres -d sapuhabis -f schema.sql
-- ============================================================

-- ---------- 1. USERS (login + account type) ----------
CREATE TABLE users (
  id             INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  email          TEXT        NOT NULL,
  password_hash  TEXT        NOT NULL,                 -- bcrypt hash, NEVER the plain password
  account_type   TEXT        NOT NULL
                 CHECK (account_type IN ('food_business', 'charity')),
  status         TEXT        NOT NULL DEFAULT 'pending' -- pending until documents are approved
                 CHECK (status IN ('pending', 'approved', 'rejected')),
  created_at     TIMESTAMPTZ NOT NULL DEFAULT now()
);
-- one account per email, ignoring upper/lower case
CREATE UNIQUE INDEX users_email_unique ON users (lower(email));

-- ---------- 2. ORGANISATIONS (registration form: Organisation step) ----------
CREATE TABLE organisations (
  id               INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id          INTEGER     NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
  name             TEXT        NOT NULL,   -- company_name
  registration_no  TEXT        NOT NULL,   -- SSM / ROS number
  business_type    TEXT        NOT NULL,   -- supermarket, bakery, food bank ...
  address          TEXT        NOT NULL,
  contact_person   TEXT        NOT NULL,
  phone            TEXT        NOT NULL,
  created_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- ---------- 3. VERIFICATION DOCUMENTS (registration: Documents step) ----------
-- Store the FILE on disk / cloud storage and keep only its path or URL here.
CREATE TABLE verification_documents (
  id           INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id      INTEGER     NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  doc_type     TEXT        NOT NULL,       -- e.g. 'SSM certificate (Form 9 or 13)'
  file_name    TEXT        NOT NULL,
  file_path    TEXT        NOT NULL,       -- path or URL of the stored file
  status       TEXT        NOT NULL DEFAULT 'pending'
               CHECK (status IN ('pending', 'approved', 'rejected')),
  uploaded_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX verification_documents_user_idx ON verification_documents (user_id);

-- ---------- 4. INVENTORY ITEMS (Food Business: Inventory + Sell screens) ----------
CREATE TABLE inventory_items (
  id                INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  owner_id          INTEGER      NOT NULL REFERENCES users(id) ON DELETE CASCADE, -- the food business
  name              TEXT         NOT NULL,
  quantity          INTEGER      NOT NULL DEFAULT 0 CHECK (quantity >= 0),
  unit              TEXT         NOT NULL DEFAULT 'packs',
  expiry_date       DATE         NOT NULL,
  price             NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (price >= 0),
  discount_percent  SMALLINT     NOT NULL DEFAULT 0
                    CHECK (discount_percent BETWEEN 0 AND 100),
  -- price after discount, always kept in sync by the database
  discounted_price  NUMERIC(10,2)
                    GENERATED ALWAYS AS (round(price * (100 - discount_percent) / 100, 2)) STORED,
  image_url         TEXT,
  created_at        TIMESTAMPTZ  NOT NULL DEFAULT now()
);
CREATE INDEX inventory_items_owner_idx ON inventory_items (owner_id, expiry_date);

-- ---------- 5. DONATION REQUESTS (Donate screen + "Confirm donation") ----------
CREATE TABLE donation_requests (
  id            INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  item_id       INTEGER     NOT NULL REFERENCES inventory_items(id) ON DELETE CASCADE,
  charity_id    INTEGER     NOT NULL REFERENCES users(id) ON DELETE CASCADE,  -- who asked
  quantity      INTEGER     NOT NULL CHECK (quantity > 0),
  status        TEXT        NOT NULL DEFAULT 'pending'
                CHECK (status IN ('pending', 'confirmed', 'cancelled')),
  created_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
  confirmed_at  TIMESTAMPTZ
);
CREATE INDEX donation_requests_item_idx   ON donation_requests (item_id, status);
CREATE INDEX donation_requests_charity_idx ON donation_requests (charity_id, status);

-- ============================================================
-- LATER FEATURES (Orders tab, bell icon, saved reports)
-- Safe to create now or add when you build those screens.
-- ============================================================

-- ---------- 6. ORDERS (customer buys discounted items, pickup) ----------
CREATE TABLE orders (
  id           INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  buyer_id     INTEGER       NOT NULL REFERENCES users(id),
  seller_id    INTEGER       NOT NULL REFERENCES users(id),   -- the food business
  status       TEXT          NOT NULL DEFAULT 'pending'
               CHECK (status IN ('pending', 'ready', 'picked_up', 'cancelled')),
  pickup_code  TEXT          UNIQUE,                          -- for "Scan pickup"
  total        NUMERIC(10,2) NOT NULL DEFAULT 0 CHECK (total >= 0),
  created_at   TIMESTAMPTZ   NOT NULL DEFAULT now()
);
CREATE INDEX orders_seller_idx ON orders (seller_id, status);
CREATE INDEX orders_buyer_idx  ON orders (buyer_id, status);

CREATE TABLE order_items (
  id          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id    INTEGER       NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  item_id     INTEGER       NOT NULL REFERENCES inventory_items(id),
  quantity    INTEGER       NOT NULL CHECK (quantity > 0),
  unit_price  NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0)  -- price at the time of purchase
);
CREATE INDEX order_items_order_idx ON order_items (order_id);

-- ---------- 7. NOTIFICATIONS (bell icon) ----------
CREATE TABLE notifications (
  id          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  user_id     INTEGER     NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title       TEXT        NOT NULL,
  body        TEXT,
  is_read     BOOLEAN     NOT NULL DEFAULT false,
  created_at  TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX notifications_user_idx ON notifications (user_id, is_read, created_at DESC);

-- ---------- 8. REPORTS ("Generate report" history) ----------
CREATE TABLE reports (
  id            INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  owner_id      INTEGER     NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  generated_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
  data          JSONB       NOT NULL   -- snapshot of items, discounts and totals
);
CREATE INDEX reports_owner_idx ON reports (owner_id, generated_at DESC);
