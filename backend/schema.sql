-- Run once:  psql -U sapu -d sapuhabis -f schema.sql

CREATE TYPE account_type AS ENUM ('food_business', 'charity');
CREATE TYPE verification_status AS ENUM ('pending', 'approved', 'rejected');

CREATE TABLE users (
    id              BIGSERIAL PRIMARY KEY,
    email           VARCHAR(255) NOT NULL UNIQUE,
    password_hash   TEXT         NOT NULL,
    account_type    account_type NOT NULL,
    contact_person  VARCHAR(150) NOT NULL,
    phone           VARCHAR(30)  NOT NULL,
    created_at      TIMESTAMPTZ  NOT NULL DEFAULT NOW()
); 
 
CREATE TABLE organisations (
    id                  BIGSERIAL PRIMARY KEY,
    user_id             BIGINT       NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    name                VARCHAR(255) NOT NULL,
    registration_no     VARCHAR(60)  NOT NULL,
    org_type            VARCHAR(120) NOT NULL,
    address             TEXT         NOT NULL,
    verification_status verification_status NOT NULL DEFAULT 'pending',
    created_at          TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

CREATE TABLE documents (
    id              BIGSERIAL PRIMARY KEY,
    organisation_id BIGINT       NOT NULL REFERENCES organisations(id) ON DELETE CASCADE,
    doc_key         VARCHAR(50)  NOT NULL,   -- e.g. ssm_certificate
    original_name   VARCHAR(255) NOT NULL,
    stored_path     TEXT         NOT NULL,
    content_type    VARCHAR(100) NOT NULL,
    size_bytes      INTEGER      NOT NULL,
    uploaded_at     TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    UNIQUE (organisation_id, doc_key)
);

CREATE INDEX idx_org_status ON organisations (verification_status);
CREATE DATABASE IF NOT EXISTS sapuhabis;
USE sapuhabis;

CREATE TABLE IF NOT EXISTS inventory_items (
  id               INT AUTO_INCREMENT PRIMARY KEY,
  name             VARCHAR(100)  NOT NULL,
  quantity         INT           NOT NULL DEFAULT 0,
  unit             VARCHAR(20)   NOT NULL DEFAULT 'packs',
  expiry_date      DATE          NOT NULL,
  price            DECIMAL(8,2)  NOT NULL DEFAULT 0,
  discount_percent TINYINT       NOT NULL DEFAULT 0,
  image_url        VARCHAR(255)  NULL
);

CREATE TABLE IF NOT EXISTS donation_requests (
  id            INT AUTO_INCREMENT PRIMARY KEY,
  item_id       INT          NOT NULL,
  charity_name  VARCHAR(150) NOT NULL,
  quantity      INT          NOT NULL,
  status        ENUM('pending','confirmed') NOT NULL DEFAULT 'pending',
  confirmed_at  DATETIME     NULL,
  FOREIGN KEY (item_id) REFERENCES inventory_items(id)
);

-- Sample data (matches the mockups)
INSERT INTO inventory_items (name, quantity, unit, expiry_date, price, image_url) VALUES
 ('Sliced Bread',     50, 'packs',   '2026-10-12', 3.40, 'bread.jpg'),
 ('Fresh Milk',       30, 'bottles', '2026-10-11', 3.40, 'milk.jpg'),
 ('Yogurt',           75, 'packs',   '2026-10-14', 3.40, 'yogurt.jpg'),
 ('Chicken Sandwich', 40, 'packs',   '2026-10-13', 3.40, 'sandwich.jpg'),
 ('Rice',             40, 'packs',   '2026-10-13', 3.40, 'rice.jpg'),
 ('Juice box',        40, 'packs',   '2026-10-13', 3.40, 'juice.jpg'),
 ('Snack',            40, 'packs',   '2026-10-13', 3.40, 'snack.jpg'),
 ('Layer cake',       40, 'packs',   '2026-10-13', 3.40, 'cake.jpg');

INSERT INTO donation_requests (item_id, charity_name, quantity) VALUES
 (1, 'Rumah Anak Yatim Pulai', 30),
 (5, 'Rumah Anak Yatim Pulai', 30),
 (6, 'Rumah Anak Yatim Pulai', 30),
 (7, 'Rumah Anak Yatim Pulai', 30),
 (8, 'Rumah Anak Yatim Pulai', 30);
