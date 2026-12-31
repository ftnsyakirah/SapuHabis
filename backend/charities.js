'use strict';

const crypto = require('node:crypto');
const { OrderError } = require('./orders');
const { GeocodeError } = require('./geocode');

/**
 * A charity profile: who is collecting, where they are (for distance to shops, pickup only),
 * and how they like to pay. NO card or bank numbers are stored: those are typed on Stripe's page.
 * There are no logins yet, so creating a profile returns a secret token (shown once) that the app
 * keeps and sends back in the X-Charity-Token header.
 */
const CHARITY_SCHEMA = `
CREATE TABLE IF NOT EXISTS charities (
  id                    TEXT PRIMARY KEY,
  token_hash            TEXT NOT NULL,
  name                  TEXT NOT NULL,
  contact_person        TEXT,
  phone                 TEXT,
  email                 TEXT,
  address               TEXT,
  lat                   DOUBLE PRECISION,
  lng                   DOUBLE PRECISION,
  max_distance_km       INTEGER NOT NULL DEFAULT 15 CHECK (max_distance_km BETWEEN 1 AND 100),
  preferred_payment     TEXT NOT NULL DEFAULT 'any' CHECK (preferred_payment IN ('any', 'fpx', 'card', 'grabpay')),
  billing_name          TEXT,
  billing_email         TEXT,
  notify_new_items      BOOLEAN NOT NULL DEFAULT TRUE,
  notify_order_updates  BOOLEAN NOT NULL DEFAULT TRUE,
  created_at            TEXT NOT NULL,
  updated_at            TEXT NOT NULL
);
`;

const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
const PHONE_RE = /^[+0-9 ()-]{7,20}$/;
const METHODS = ['any', 'fpx', 'card', 'grabpay'];
const FIELDS = [
  'name', 'contact_person', 'phone', 'email', 'address', 'lat', 'lng', 'max_distance_km',
  'preferred_payment', 'billing_name', 'billing_email', 'notify_new_items', 'notify_order_updates',
];

const sha256 = (text) => crypto.createHash('sha256').update(text).digest('hex');
const newId = () => `chr_${crypto.randomBytes(8).toString('hex')}`;
const iso = (d) => d.toISOString();

/** Validates the fields that are present. `partial` = update (nothing is required). */
function parseProfile(body, { partial }) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw new OrderError(400, 'invalid_profile', 'Request body must be a JSON object', ['body must be a JSON object']);
  }
  const errors = [];
  const out = {};
  const has = (k) => body[k] !== undefined;
  const text = (key, { max, required = false, re, reMsg }) => {
    if (!has(key)) {
      if (required && !partial) errors.push(`${key} is required`);
      return;
    }
    const raw = body[key];
    if (raw === null || raw === '') {
      if (required) errors.push(`${key} is required`);
      else out[key] = null;
      return;
    }
    if (typeof raw !== 'string') return errors.push(`${key} must be text`);
    const value = raw.trim();
    if (required && value.length < 2) return errors.push(`${key} must be at least 2 characters`);
    if (value.length > max) return errors.push(`${key} must be at most ${max} characters`);
    if (re && !re.test(value)) return errors.push(reMsg);
    out[key] = value;
  };

  text('name', { max: 100, required: true });
  text('contact_person', { max: 100 });
  text('phone', { max: 20, re: PHONE_RE, reMsg: 'phone must be a valid phone number' });
  text('email', { max: 254, re: EMAIL_RE, reMsg: 'email must be a valid email address' });
  text('address', { max: 250 });
  text('billing_name', { max: 100 });
  text('billing_email', { max: 254, re: EMAIL_RE, reMsg: 'billing_email must be a valid email address' });

  const num = (key, lo, hi) => {
    if (!has(key)) return;
    if (body[key] === null) return void (out[key] = null);
    if (typeof body[key] !== 'number' || !Number.isFinite(body[key]) || body[key] < lo || body[key] > hi) {
      return errors.push(`${key} must be a number from ${lo} to ${hi}`);
    }
    out[key] = body[key];
  };
  num('lat', -90, 90);
  num('lng', -180, 180);
  if ((out.lat === undefined) !== (out.lng === undefined)) errors.push('lat and lng must be sent together');

  if (has('max_distance_km')) {
    const d = body.max_distance_km;
    if (!Number.isInteger(d) || d < 1 || d > 100) errors.push('max_distance_km must be a whole number from 1 to 100');
    else out.max_distance_km = d;
  }
  if (has('preferred_payment')) {
    if (!METHODS.includes(body.preferred_payment)) errors.push(`preferred_payment must be one of: ${METHODS.join(', ')}`);
    else out.preferred_payment = body.preferred_payment;
  }
  for (const key of ['notify_new_items', 'notify_order_updates']) {
    if (!has(key)) continue;
    if (typeof body[key] !== 'boolean') errors.push(`${key} must be true or false`);
    else out[key] = body[key];
  }

  if (errors.length) throw new OrderError(400, 'invalid_profile', errors.join('; '), errors);
  return out;
}

function profileView(row) {
  return {
    id: row.id,
    name: row.name,
    contact_person: row.contact_person,
    phone: row.phone,
    email: row.email,
    address: row.address,
    lat: row.lat,
    lng: row.lng,
    has_location: row.lat !== null && row.lng !== null,
    max_distance_km: row.max_distance_km,
    preferred_payment: row.preferred_payment,
    billing_name: row.billing_name,
    billing_email: row.billing_email,
    notify_new_items: row.notify_new_items,
    notify_order_updates: row.notify_order_updates,
    updated_at: row.updated_at,
  };
}

/** Finds the location for a changed address. Returns {lat, lng} (or {} when there is no address). */
async function locate(ctx, address) {
  if (!address) return { lat: null, lng: null };
  let hit;
  try {
    hit = await ctx.geocoder(address);
  } catch (err) {
    if (err instanceof GeocodeError) {
      throw new OrderError(503, 'geocoder_unavailable', 'Could not look up that address right now. Try again in a moment.');
    }
    throw err;
  }
  if (!hit) {
    throw new OrderError(422, 'address_not_found', 'We could not find that address. Add the town and postcode and try again.');
  }
  return { lat: hit.lat, lng: hit.lng };
}

async function createCharity(ctx, body) {
  const p = parseProfile(body, { partial: false });
  if (p.lat === undefined && p.address) Object.assign(p, await locate(ctx, p.address));
  const now = iso(ctx.now());
  const id = newId();
  const token = crypto.randomBytes(24).toString('hex');
  const row = {
    contact_person: null, phone: null, email: null, address: null, lat: null, lng: null,
    max_distance_km: 15, preferred_payment: 'any', billing_name: null, billing_email: null,
    notify_new_items: true, notify_order_updates: true,
    ...p,
  };
  await ctx.db.run(
    `INSERT INTO charities (id, token_hash, name, contact_person, phone, email, address, lat, lng,
       max_distance_km, preferred_payment, billing_name, billing_email, notify_new_items,
       notify_order_updates, created_at, updated_at)
     VALUES (:id, :hash, :name, :contact_person, :phone, :email, :address, :lat, :lng,
       :max_distance_km, :preferred_payment, :billing_name, :billing_email, :notify_new_items,
       :notify_order_updates, :now, :now)`,
    { id, hash: sha256(token), now, ...row },
  );
  return { ...profileView({ id, updated_at: now, ...row }), token };
}

async function authedCharity(ctx, id, token) {
  const row = await ctx.db.get('SELECT * FROM charities WHERE id = :id', { id });
  const given = Buffer.from(sha256(String(token || '')));
  const want = Buffer.from(row ? row.token_hash : sha256('no such charity'));
  const same = given.length === want.length && crypto.timingSafeEqual(given, want);
  // Same answer for "no such charity" and "wrong token", so ids cannot be probed.
  if (!row || !same) throw new OrderError(401, 'invalid_charity_token', 'Missing or wrong profile token');
  return row;
}

async function getCharity(ctx, id, token) {
  return profileView(await authedCharity(ctx, id, token));
}

async function updateCharity(ctx, id, token, body) {
  const current = await authedCharity(ctx, id, token);
  const p = parseProfile(body, { partial: true });
  const addressChanged = p.address !== undefined && p.address !== current.address;
  if (p.lat === undefined && addressChanged) Object.assign(p, await locate(ctx, p.address));

  const keys = FIELDS.filter((k) => p[k] !== undefined);
  if (keys.length) {
    await ctx.db.run(
      `UPDATE charities SET ${keys.map((k) => `${k} = :${k}`).join(', ')}, updated_at = :now WHERE id = :id`,
      { ...p, id, now: iso(ctx.now()) },
    );
  }
  return profileView(await ctx.db.get('SELECT * FROM charities WHERE id = :id', { id }));
}

module.exports = { CHARITY_SCHEMA, createCharity, getCharity, updateCharity };
