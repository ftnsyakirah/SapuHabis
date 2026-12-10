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
