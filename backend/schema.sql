-- SapuHabis database schema (PostgreSQL)
--
-- Run:  psql -U sapu -d sapuhabis -f schema.sql
--
-- SAFE TO RUN MORE THAN ONCE: tables/types that already exist are skipped, and the
-- sample data is only inserted while its table is still empty.
-- NOTE: this file is PostgreSQL only. Do not paste MySQL syntax into it
-- (AUTO_INCREMENT, USE, TINYINT, DATETIME, inline ENUM(...) ...).

-- =====================================================================
-- 1) Types (CREATE TYPE has no IF NOT EXISTS, so we check manually)
-- =====================================================================
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'account_type') THEN
        CREATE TYPE account_type AS ENUM ('food_business', 'charity');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'verification_status') THEN
        CREATE TYPE verification_status AS ENUM ('pending', 'approved', 'rejected');
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'donation_status') THEN
        CREATE TYPE donation_status AS ENUM ('pending', 'confirmed');
    END IF;
END
$$;

-- =====================================================================
-- 2) Accounts: register / login / document upload
-- =====================================================================
CREATE TABLE IF NOT EXISTS users (
    id              BIGSERIAL    PRIMARY KEY,
    email           VARCHAR(255) NOT NULL UNIQUE,
    password_hash   TEXT         NOT NULL,
    account_type    account_type NOT NULL,
    contact_person  VARCHAR(150) NOT NULL,
    phone           VARCHAR(30)  NOT NULL,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS organisations (
    id                  BIGSERIAL    PRIMARY KEY,
    user_id             BIGINT       NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    name                VARCHAR(255) NOT NULL,
    registration_no     VARCHAR(60)  NOT NULL,
    org_type            VARCHAR(120) NOT NULL,
    address             TEXT         NOT NULL,
    verification_status verification_status NOT NULL DEFAULT 'pending',
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS documents (
    id              BIGSERIAL    PRIMARY KEY,
    organisation_id BIGINT       NOT NULL REFERENCES organisations(id) ON DELETE CASCADE,
    doc_key         VARCHAR(50)  NOT NULL,   -- e.g. ssm_certificate
    original_name   VARCHAR(255) NOT NULL,
    stored_path     TEXT         NOT NULL,
    content_type    VARCHAR(100) NOT NULL,
    size_bytes      INTEGER      NOT NULL,
    uploaded_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    UNIQUE (organisation_id, doc_key)
);

CREATE INDEX IF NOT EXISTS idx_org_status ON organisations (verification_status);

-- =====================================================================
-- 3) Inventory and donations (teammate's tables, converted from MySQL)
-- =====================================================================
CREATE TABLE IF NOT EXISTS inventory_items (
    id               SERIAL        PRIMARY KEY,
    name             VARCHAR(100)  NOT NULL,
    quantity         INTEGER       NOT NULL DEFAULT 0,
    unit             VARCHAR(20)   NOT NULL DEFAULT 'packs',
    expiry_date      DATE          NOT NULL,
    price            NUMERIC(8,2)  NOT NULL DEFAULT 0,
    discount_percent SMALLINT      NOT NULL DEFAULT 0,
    image_url        VARCHAR(255)
);

CREATE TABLE IF NOT EXISTS donation_requests (
    id            SERIAL          PRIMARY KEY,
    item_id       INTEGER         NOT NULL REFERENCES inventory_items(id),
    charity_name  VARCHAR(150)    NOT NULL,
    quantity      INTEGER         NOT NULL,
    status        donation_status NOT NULL DEFAULT 'pending',
    confirmed_at  TIMESTAMPTZ
);

-- =====================================================================
-- 4) Sample data (matches the mockups). Only inserted if the table is empty.
-- =====================================================================
INSERT INTO inventory_items (name, quantity, unit, expiry_date, price, image_url)
SELECT * FROM (VALUES
    ('Sliced Bread',     50, 'packs',   DATE '2026-10-12', 3.40, 'bread.jpg'),
    ('Fresh Milk',       30, 'bottles', DATE '2026-10-11', 3.40, 'milk.jpg'),
    ('Yogurt',           75, 'packs',   DATE '2026-10-14', 3.40, 'yogurt.jpg'),
    ('Chicken Sandwich', 40, 'packs',   DATE '2026-10-13', 3.40, 'sandwich.jpg'),
    ('Rice',             40, 'packs',   DATE '2026-10-13', 3.40, 'rice.jpg'),
    ('Juice box',        40, 'packs',   DATE '2026-10-13', 3.40, 'juice.jpg'),
    ('Snack',            40, 'packs',   DATE '2026-10-13', 3.40, 'snack.jpg'),
    ('Layer cake',       40, 'packs',   DATE '2026-10-13', 3.40, 'cake.jpg')
) AS v(name, quantity, unit, expiry_date, price, image_url)
WHERE NOT EXISTS (SELECT 1 FROM inventory_items);

-- Looks items up by name instead of fixed ids, so it still works if ids differ.
INSERT INTO donation_requests (item_id, charity_name, quantity)
SELECT i.id, 'Rumah Anak Yatim Pulai', 30
FROM inventory_items i
WHERE i.name IN ('Sliced Bread', 'Rice', 'Juice box', 'Snack', 'Layer cake')
  AND NOT EXISTS (SELECT 1 FROM donation_requests);
 