'use strict';

const crypto = require('node:crypto');
const { toIso, senToRm } = require('./catalog');
const { PaymentError, SUPPORTED_METHODS } = require('./payments');

const MAX_QUANTITY_PER_ORDER = 10;
const PICKUP_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; 
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const ORDER_SCHEMA = `
CREATE TABLE IF NOT EXISTS orders (
  id                 TEXT PRIMARY KEY,   -- ord_<random>; unguessable, acts as the order's access token
  listing_id         INTEGER NOT NULL REFERENCES listings(id),
  quantity           INTEGER NOT NULL CHECK (quantity > 0),
  unit_price_sen     INTEGER NOT NULL,
  amount_sen         INTEGER NOT NULL,
  currency           TEXT NOT NULL DEFAULT 'myr',
  status             TEXT NOT NULL CHECK (status IN
                       ('pending','paid','failed','expired','cancelled','refund_required','refunded')),
  requested_method   TEXT NOT NULL,      -- any | card | fpx | grabpay | free
  buyer_email        TEXT,
  provider           TEXT,
  provider_session_id TEXT,
  provider_payment_ref TEXT,             -- Stripe PaymentIntent id, needed for refunds
  checkout_url       TEXT,
  pickup_code        TEXT,
  hold_expires_at    TEXT NOT NULL,
  created_at         TEXT NOT NULL,
  paid_at            TEXT,
  accepted_at        TEXT,               -- set when the shop confirms it has received the order
  updated_at         TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_orders_status_hold ON orders(status, hold_expires_at);
CREATE TABLE IF NOT EXISTS webhook_events (
  event_id    TEXT PRIMARY KEY,
  type        TEXT NOT NULL,
  received_at TEXT NOT NULL
);
`;

/** Adds columns introduced after the first release to a database that already exists. */
async function migrateOrderSchema(db) {
  await db.exec('ALTER TABLE orders ADD COLUMN IF NOT EXISTS accepted_at TEXT');
}

class OrderError extends Error {
  constructor(status, code, message, details) {
    super(message || code);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

const newOrderId = () => `ord_${crypto.randomBytes(12).toString('hex')}`;

function newPickupCode() {
  let code = '';
  for (let i = 0; i < 6; i++) code += PICKUP_ALPHABET[crypto.randomInt(PICKUP_ALPHABET.length)];
  return code;
}

function orderView(row) {
  return {
    id: row.id,
    status: row.status,
    listing: {
      id: row.listing_id,
      title: row.listing_title,
      business_name: row.business_name,
      pickup_start: row.pickup_start,
      pickup_end: row.pickup_end,
    },
    quantity: row.quantity,
    unit_price: senToRm(row.unit_price_sen),
    amount: senToRm(row.amount_sen),
    currency: row.currency.toUpperCase(),
    payment_method: row.requested_method,
    checkout_url: row.status === 'pending' ? row.checkout_url : null,
    pickup_code: row.status === 'paid' ? row.pickup_code : null, 
    hold_expires_at: row.hold_expires_at,
    created_at: row.created_at,
    paid_at: row.paid_at,
    accepted_at: row.accepted_at || null,
    // Only meaningful once paid: awaiting_shop -> accepted. The app shows
    // these as Pending and Scheduled.
    shop_status: row.status === 'paid' ? (row.accepted_at ? 'accepted' : 'awaiting_shop') : null,
  };
}

function loadOrder(db, id) {
  return db.get(
    `SELECT o.*, l.title AS listing_title, l.pickup_start, l.pickup_end, b.name AS business_name
     FROM orders o
     JOIN listings l ON l.id = o.listing_id
     JOIN businesses b ON b.id = l.business_id
     WHERE o.id = :id`,
    { id },
  );
}

function parseCreateOrder(body) {
  const errors = [];
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw new OrderError(400, 'invalid_order', 'Request body must be a JSON object', ['body must be a JSON object']);
  }
  const listingId = body.listing_id;
  if (!Number.isInteger(listingId) || listingId < 1) errors.push('listing_id must be a whole number');

  const quantity = body.quantity === undefined ? 1 : body.quantity;
  if (!Number.isInteger(quantity) || quantity < 1 || quantity > MAX_QUANTITY_PER_ORDER) {
    errors.push(`quantity must be a whole number from 1 to ${MAX_QUANTITY_PER_ORDER}`);
  }

  const method = body.payment_method === undefined ? 'any' : body.payment_method;
  if (method !== 'any' && !SUPPORTED_METHODS.includes(method)) {
    errors.push(`payment_method must be one of: any, ${SUPPORTED_METHODS.join(', ')}`);
  }

  let email = null;
  if (body.buyer_email !== undefined && body.buyer_email !== null && body.buyer_email !== '') {
    if (typeof body.buyer_email !== 'string' || body.buyer_email.length > 254 || !EMAIL_RE.test(body.buyer_email)) {
      errors.push('buyer_email must be a valid email address');
    } else {
      email = body.buyer_email;
    }
  }

  if (errors.length) throw new OrderError(400, 'invalid_order', errors.join('; '), errors);
  return { listingId, quantity, method, email };
}


async function releaseOrderTx(db, id, newStatus, now) {
  const res = await db.run(
    "UPDATE orders SET status = :s, updated_at = :now WHERE id = :id AND status = 'pending'",
    { s: newStatus, now: toIso(now), id },
  );
  if (res.changes !== 1) return false;
  const order = await db.get('SELECT listing_id, quantity FROM orders WHERE id = :id', { id });
  await db.run('UPDATE listings SET quantity = quantity + :q WHERE id = :lid', {
    q: order.quantity,
    lid: order.listing_id,
  });
  return true;
}

async function expireStaleOrders(ctx) {
  const now = ctx.now();
  const stale = await ctx.db.all(
    "SELECT id, provider_session_id FROM orders WHERE status = 'pending' AND hold_expires_at <= :now",
    { now: toIso(now) },
  );

  for (const row of stale) {
    const released = await ctx.db.tx((t) => releaseOrderTx(t, row.id, 'expired', now));
    if (released && row.provider_session_id && ctx.gateway) {
      ctx.gateway.expireCheckoutSession(row.provider_session_id).catch(() => {});
    }
  }

  const needRefund = await ctx.db.all(
    "SELECT id, provider_payment_ref FROM orders WHERE status = 'refund_required' AND provider_payment_ref IS NOT NULL",
  );
  for (const row of needRefund) {
    await issueRefund(ctx, { orderId: row.id, paymentIntent: row.provider_payment_ref });
  }
  return stale.length;
}

async function issueRefund(ctx, { orderId, paymentIntent }) {
  if (!ctx.gateway) return;
  try {
    await ctx.gateway.refund({ paymentIntentId: paymentIntent, orderId });
    await ctx.db.run(
      "UPDATE orders SET status = 'refunded', updated_at = :now WHERE id = :id AND status = 'refund_required'",
      { now: toIso(ctx.now()), id: orderId },
    );
  } catch (err) {
    console.error(`REFUND FAILED for order ${orderId}: ${err.message}`);
  }
}


async function createOrder(ctx, body) {
  const { db } = ctx;
  const p = parseCreateOrder(body);
  const now = ctx.now();
  await expireStaleOrders(ctx);

  const orderId = newOrderId();
  const holdExpires = new Date(now.getTime() + ctx.holdMinutes * 60 * 1000);

  const listing = await db.tx(async (t) => {
    const l = await t.get(
      `SELECT l.id, l.title, l.price_sen, l.quantity, l.pickup_start, l.pickup_end, b.name AS business_name
       FROM listings l JOIN businesses b ON b.id = l.business_id
       WHERE l.id = :id AND l.expiry_at > :now`,
      { id: p.listingId, now: toIso(now) },
    );
    if (!l) throw new OrderError(404, 'listing_not_found', 'This listing is no longer available');

    const amount = l.price_sen * p.quantity;
    const free = amount === 0;
    if (!free && !ctx.gateway) {
      throw new OrderError(503, 'payments_not_configured', 'Online payments are not available right now');
    }

    const reserved = await t.run(
      'UPDATE listings SET quantity = quantity - :q WHERE id = :id AND quantity >= :q',
      { q: p.quantity, id: l.id },
    );
    if (reserved.changes !== 1) {
      throw new OrderError(409, 'not_enough_stock', l.quantity > 0 ? `Only ${l.quantity} left` : 'Sold out');
    }

    await t.run(
      `INSERT INTO orders (id, listing_id, quantity, unit_price_sen, amount_sen, currency, status,
         requested_method, buyer_email, provider, hold_expires_at, created_at, updated_at, pickup_code, paid_at)
       VALUES (:id, :listing_id, :quantity, :unit, :amount, 'myr', :status,
         :method, :email, :provider, :hold, :now, :now, :code, :paid_at)`,
      {
        id: orderId,
        listing_id: l.id,
        quantity: p.quantity,
        unit: l.price_sen,
        amount,
        status: free ? 'paid' : 'pending',
        method: free ? 'free' : p.method,
        email: p.email,
        provider: free ? null : 'stripe',
        hold: toIso(holdExpires),
        now: toIso(now),
        code: free ? newPickupCode() : null,
        paid_at: free ? toIso(now) : null,
      },
    );
    return { ...l, amount, free };
  });

  if (listing.free) return orderView(await loadOrder(db, orderId));

  try {
    const session = await ctx.gateway.createCheckoutSession({
      orderId,
      title: listing.title,
      description: `${listing.business_name} - pickup`,
      unitAmountSen: listing.amount / p.quantity,
      quantity: p.quantity,
      methods: p.method === 'any' ? SUPPORTED_METHODS : [p.method],
      successUrl: `${ctx.baseUrl}/payment/success?order_id=${orderId}`,
      cancelUrl: `${ctx.baseUrl}/payment/cancel?order_id=${orderId}`,
      expiresAtUnix: Math.floor(holdExpires.getTime() / 1000),
      customerEmail: p.email,
    });
    await db.run(
      'UPDATE orders SET provider_session_id = :sid, checkout_url = :url, updated_at = :now WHERE id = :id',
      { sid: session.id, url: session.url, now: toIso(now), id: orderId },
    );
  } catch (err) {
    await db.tx((t) => releaseOrderTx(t, orderId, 'failed', now));
    throw err instanceof PaymentError ? err : new PaymentError('Could not start the payment');
  }
  return orderView(await loadOrder(db, orderId));
}

async function getOrder(ctx, id) {
  await expireStaleOrders(ctx);
  const row = await loadOrder(ctx.db, id);
  if (!row) throw new OrderError(404, 'order_not_found', 'Order not found');
  return orderView(row);
}

/** The shop confirms it has received a paid (or free) order. Safe to call twice. */
async function acceptOrder(ctx, id) {
  const row = await loadOrder(ctx.db, id);
  if (!row) throw new OrderError(404, 'order_not_found', 'Order not found');
  if (row.status !== 'paid') {
    throw new OrderError(409, 'not_paid', 'Only paid or free orders can be accepted');
  }
  const now = toIso(ctx.now());
  await ctx.db.run(
    "UPDATE orders SET accepted_at = :now, updated_at = :now WHERE id = :id AND status = 'paid' AND accepted_at IS NULL",
    { now, id },
  );
  return orderView(await loadOrder(ctx.db, id));
}

/** Orders a shop needs to act on. `status` is awaiting_shop (default) or accepted. */
async function listShopOrders(ctx, { status = 'awaiting_shop', businessId } = {}) {
  if (!['awaiting_shop', 'accepted'].includes(status)) {
    throw new OrderError(400, 'invalid_query', 'status must be awaiting_shop or accepted');
  }
  if (businessId !== undefined && (!Number.isInteger(businessId) || businessId < 1)) {
    throw new OrderError(400, 'invalid_query', 'business_id must be a whole number');
  }
  const rows = await ctx.db.all(
    `SELECT o.*, l.title AS listing_title, l.pickup_start, l.pickup_end, b.name AS business_name
     FROM orders o
     JOIN listings l ON l.id = o.listing_id
     JOIN businesses b ON b.id = l.business_id
     WHERE o.status = 'paid'
       AND (o.accepted_at IS NOT NULL) = CAST(:accepted AS BOOLEAN)
       AND (CAST(:bid AS INTEGER) IS NULL OR b.id = CAST(:bid AS INTEGER))
     ORDER BY o.paid_at ASC
     LIMIT 100`,
    { accepted: status === 'accepted', bid: businessId ?? null },
  );
  // The pickup code is for the buyer to show at the counter, so it is not listed here.
  return rows.map((r) => ({ ...orderView(r), pickup_code: null }));
}

async function cancelOrder(ctx, id) {
  const row = await loadOrder(ctx.db, id);
  if (!row) throw new OrderError(404, 'order_not_found', 'Order not found');

  if (row.status === 'pending') {
    await ctx.db.tx((t) => releaseOrderTx(t, id, 'cancelled', ctx.now()));
    if (row.provider_session_id && ctx.gateway) {
      ctx.gateway.expireCheckoutSession(row.provider_session_id).catch(() => {});
    }
  } else if (!['cancelled', 'expired', 'failed'].includes(row.status)) {
    throw new OrderError(409, 'cannot_cancel', 'A paid order cannot be cancelled here');
  }
  return orderView(await loadOrder(ctx.db, id));
}


async function findOrderForSession(db, session) {
  const id = session.client_reference_id || session.metadata?.order_id;
  return id ? db.get('SELECT * FROM orders WHERE id = :id', { id }) : undefined;
}

async function setPaymentRef(db, orderId, ref) {
  if (ref) await db.run('UPDATE orders SET provider_payment_ref = :ref WHERE id = :id', { ref, id: orderId });
}

async function markRefundRequired(db, order, ref, now) {
  if (order.status === 'pending') {
    await releaseOrderTx(db, order.id, 'refund_required', now);
  } else {
    await db.run("UPDATE orders SET status = 'refund_required', updated_at = :now WHERE id = :id", {
      now: toIso(now),
      id: order.id,
    });
  }
  await setPaymentRef(db, order.id, ref);
  return { result: 'processed', refund: ref ? { orderId: order.id, paymentIntent: ref } : null };
}

async function onPaid(db, session, now) {
  const order = await findOrderForSession(db, session);
  if (!order) return { result: 'ignored' };
  const ref = typeof session.payment_intent === 'string' ? session.payment_intent : null;

  if (session.amount_total !== order.amount_sen || String(session.currency).toLowerCase() !== order.currency) {
    console.error(`AMOUNT MISMATCH on order ${order.id}: expected ${order.amount_sen}, got ${session.amount_total}`);
    return markRefundRequired(db, order, ref, now);
  }

  const markPaid = () =>
    db.run(
      `UPDATE orders SET status = 'paid', pickup_code = :code, paid_at = :now, updated_at = :now,
         provider_payment_ref = COALESCE(CAST(:ref AS TEXT), provider_payment_ref)
       WHERE id = :id`,
      { code: newPickupCode(), now: toIso(now), ref, id: order.id },
    );

  switch (order.status) {
    case 'pending':
      await markPaid();
      return { result: 'processed' };
    case 'paid':
    case 'refunded':
    case 'refund_required':
      return { result: 'processed' };
    default: {
      const took = await db.run(
        `UPDATE listings SET quantity = quantity - :q
         WHERE id = :lid AND quantity >= :q AND expiry_at > :now`,
        { q: order.quantity, lid: order.listing_id, now: toIso(now) },
      );
      if (took.changes === 1) {
        await markPaid();
        return { result: 'processed' };
      }
      return markRefundRequired(db, order, ref, now); 
    }
  }
}

async function onNotPaid(db, session, newStatus, now) {
  const order = await findOrderForSession(db, session);
  if (!order) return { result: 'ignored' };
  await releaseOrderTx(db, order.id, newStatus, now);
  return { result: 'processed' };
}

async function applyStripeEvent(db, event, now) {
  const session = event.data?.object;
  if (!session) return { result: 'ignored' };
  switch (event.type) {
    case 'checkout.session.completed': {
      if (session.payment_status === 'paid') return onPaid(db, session, now);
      const order = await findOrderForSession(db, session);
      if (order && typeof session.payment_intent === 'string') await setPaymentRef(db, order.id, session.payment_intent);
      return { result: 'processed' };
    }
    case 'checkout.session.async_payment_succeeded':
      return onPaid(db, session, now);
    case 'checkout.session.async_payment_failed':
      return onNotPaid(db, session, 'failed', now);
    case 'checkout.session.expired':
      return onNotPaid(db, session, 'expired', now);
    default:
      return { result: 'ignored' };
  }
}

async function handleWebhookEvent(ctx, event) {
  if (!event || typeof event.id !== 'string' || typeof event.type !== 'string') {
    throw new OrderError(400, 'invalid_event', 'Malformed event');
  }
  const now = ctx.now();
  let outcome = { result: 'duplicate' };

  await ctx.db.tx(async (t) => {
    const inserted = await t.run(
      `INSERT INTO webhook_events (event_id, type, received_at) VALUES (:id, :type, :at)
       ON CONFLICT (event_id) DO NOTHING`,
      { id: event.id, type: event.type, at: toIso(now) },
    );
    if (inserted.changes === 1) outcome = await applyStripeEvent(t, event, now);
  });

  if (outcome.refund) await issueRefund(ctx, outcome.refund); 
  return outcome.result;
}

module.exports = {
  ORDER_SCHEMA,
  migrateOrderSchema,
  MAX_QUANTITY_PER_ORDER,
  OrderError,
  createOrder,
  getOrder,
  cancelOrder,
  acceptOrder,
  listShopOrders,
  expireStaleOrders,
  handleWebhookEvent,
};
'use strict';

const crypto = require('node:crypto');
const { toIso, senToRm } = require('./catalog');
const { PaymentError, SUPPORTED_METHODS } = require('./payments');

const MAX_QUANTITY_PER_ORDER = 10;
const PICKUP_ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; 
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

const ORDER_SCHEMA = `
CREATE TABLE IF NOT EXISTS orders (
  id                 TEXT PRIMARY KEY,   -- ord_<random>; unguessable, acts as the order's access token
  listing_id         INTEGER NOT NULL REFERENCES listings(id),
  quantity           INTEGER NOT NULL CHECK (quantity > 0),
  unit_price_sen     INTEGER NOT NULL,
  amount_sen         INTEGER NOT NULL,
  currency           TEXT NOT NULL DEFAULT 'myr',
  status             TEXT NOT NULL CHECK (status IN
                       ('pending','paid','failed','expired','cancelled','refund_required','refunded')),
  requested_method   TEXT NOT NULL,      -- any | card | fpx | grabpay | free
  buyer_email        TEXT,
  provider           TEXT,
  provider_session_id TEXT,
  provider_payment_ref TEXT,             -- Stripe PaymentIntent id, needed for refunds
  checkout_url       TEXT,
  pickup_code        TEXT,
  hold_expires_at    TEXT NOT NULL,
  created_at         TEXT NOT NULL,
  paid_at            TEXT,
  accepted_at        TEXT,               -- set when the shop confirms it has received the order
  updated_at         TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_orders_status_hold ON orders(status, hold_expires_at);
CREATE TABLE IF NOT EXISTS webhook_events (
  event_id    TEXT PRIMARY KEY,
  type        TEXT NOT NULL,
  received_at TEXT NOT NULL
);
`;

async function migrateOrderSchema(db) {
  await db.exec('ALTER TABLE orders ADD COLUMN IF NOT EXISTS accepted_at TEXT');
}

class OrderError extends Error {
  constructor(status, code, message, details) {
    super(message || code);
    this.status = status;
    this.code = code;
    this.details = details;
  }
}

const newOrderId = () => `ord_${crypto.randomBytes(12).toString('hex')}`;

function newPickupCode() {
  let code = '';
  for (let i = 0; i < 6; i++) code += PICKUP_ALPHABET[crypto.randomInt(PICKUP_ALPHABET.length)];
  return code;
}

function orderView(row) {
  return {
    id: row.id,
    status: row.status,
    listing: {
      id: row.listing_id,
      title: row.listing_title,
      business_name: row.business_name,
      pickup_start: row.pickup_start,
      pickup_end: row.pickup_end,
    },
    quantity: row.quantity,
    unit_price: senToRm(row.unit_price_sen),
    amount: senToRm(row.amount_sen),
    currency: row.currency.toUpperCase(),
    payment_method: row.requested_method,
    checkout_url: row.status === 'pending' ? row.checkout_url : null,
    pickup_code: row.status === 'paid' ? row.pickup_code : null, 
    hold_expires_at: row.hold_expires_at,
    created_at: row.created_at,
    paid_at: row.paid_at,
    accepted_at: row.accepted_at || null,
    shop_status: row.status === 'paid' ? (row.accepted_at ? 'accepted' : 'awaiting_shop') : null,
  };
}

function loadOrder(db, id) {
  return db.get(
    `SELECT o.*, l.title AS listing_title, l.pickup_start, l.pickup_end, b.name AS business_name
     FROM orders o
     JOIN listings l ON l.id = o.listing_id
     JOIN businesses b ON b.id = l.business_id
     WHERE o.id = :id`,
    { id },
  );
}

function parseCreateOrder(body) {
  const errors = [];
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw new OrderError(400, 'invalid_order', 'Request body must be a JSON object', ['body must be a JSON object']);
  }
  const listingId = body.listing_id;
  if (!Number.isInteger(listingId) || listingId < 1) errors.push('listing_id must be a whole number');

  const quantity = body.quantity === undefined ? 1 : body.quantity;
  if (!Number.isInteger(quantity) || quantity < 1 || quantity > MAX_QUANTITY_PER_ORDER) {
    errors.push(`quantity must be a whole number from 1 to ${MAX_QUANTITY_PER_ORDER}`);
  }

  const method = body.payment_method === undefined ? 'any' : body.payment_method;
  if (method !== 'any' && !SUPPORTED_METHODS.includes(method)) {
    errors.push(`payment_method must be one of: any, ${SUPPORTED_METHODS.join(', ')}`);
  }

  let email = null;
  if (body.buyer_email !== undefined && body.buyer_email !== null && body.buyer_email !== '') {
    if (typeof body.buyer_email !== 'string' || body.buyer_email.length > 254 || !EMAIL_RE.test(body.buyer_email)) {
      errors.push('buyer_email must be a valid email address');
    } else {
      email = body.buyer_email;
    }
  }

  if (errors.length) throw new OrderError(400, 'invalid_order', errors.join('; '), errors);
  return { listingId, quantity, method, email };
}


async function releaseOrderTx(db, id, newStatus, now) {
  const res = await db.run(
    "UPDATE orders SET status = :s, updated_at = :now WHERE id = :id AND status = 'pending'",
    { s: newStatus, now: toIso(now), id },
  );
  if (res.changes !== 1) return false;
  const order = await db.get('SELECT listing_id, quantity FROM orders WHERE id = :id', { id });
  await db.run('UPDATE listings SET quantity = quantity + :q WHERE id = :lid', {
    q: order.quantity,
    lid: order.listing_id,
  });
  return true;
}

async function expireStaleOrders(ctx) {
  const now = ctx.now();
  const stale = await ctx.db.all(
    "SELECT id, provider_session_id FROM orders WHERE status = 'pending' AND hold_expires_at <= :now",
    { now: toIso(now) },
  );

  for (const row of stale) {
    const released = await ctx.db.tx((t) => releaseOrderTx(t, row.id, 'expired', now));
    if (released && row.provider_session_id && ctx.gateway) {
      ctx.gateway.expireCheckoutSession(row.provider_session_id).catch(() => {});
    }
  }

  const needRefund = await ctx.db.all(
    "SELECT id, provider_payment_ref FROM orders WHERE status = 'refund_required' AND provider_payment_ref IS NOT NULL",
  );
  for (const row of needRefund) {
    await issueRefund(ctx, { orderId: row.id, paymentIntent: row.provider_payment_ref });
  }
  return stale.length;
}

async function issueRefund(ctx, { orderId, paymentIntent }) {
  if (!ctx.gateway) return;
  try {
    await ctx.gateway.refund({ paymentIntentId: paymentIntent, orderId });
    await ctx.db.run(
      "UPDATE orders SET status = 'refunded', updated_at = :now WHERE id = :id AND status = 'refund_required'",
      { now: toIso(ctx.now()), id: orderId },
    );
  } catch (err) {
    console.error(`REFUND FAILED for order ${orderId}: ${err.message}`);
  }
}


async function createOrder(ctx, body) {
  const { db } = ctx;
  const p = parseCreateOrder(body);
  const now = ctx.now();
  await expireStaleOrders(ctx);

  const orderId = newOrderId();
  const holdExpires = new Date(now.getTime() + ctx.holdMinutes * 60 * 1000);

  const listing = await db.tx(async (t) => {
    const l = await t.get(
      `SELECT l.id, l.title, l.price_sen, l.quantity, l.pickup_start, l.pickup_end, b.name AS business_name
       FROM listings l JOIN businesses b ON b.id = l.business_id
       WHERE l.id = :id AND l.expiry_at > :now`,
      { id: p.listingId, now: toIso(now) },
    );
    if (!l) throw new OrderError(404, 'listing_not_found', 'This listing is no longer available');

    const amount = l.price_sen * p.quantity;
    const free = amount === 0;
    if (!free && !ctx.gateway) {
      throw new OrderError(503, 'payments_not_configured', 'Online payments are not available right now');
    }

    const reserved = await t.run(
      'UPDATE listings SET quantity = quantity - :q WHERE id = :id AND quantity >= :q',
      { q: p.quantity, id: l.id },
    );
    if (reserved.changes !== 1) {
      throw new OrderError(409, 'not_enough_stock', l.quantity > 0 ? `Only ${l.quantity} left` : 'Sold out');
    }

    await t.run(
      `INSERT INTO orders (id, listing_id, quantity, unit_price_sen, amount_sen, currency, status,
         requested_method, buyer_email, provider, hold_expires_at, created_at, updated_at, pickup_code, paid_at)
       VALUES (:id, :listing_id, :quantity, :unit, :amount, 'myr', :status,
         :method, :email, :provider, :hold, :now, :now, :code, :paid_at)`,
      {
        id: orderId,
        listing_id: l.id,
        quantity: p.quantity,
        unit: l.price_sen,
        amount,
        status: free ? 'paid' : 'pending',
        method: free ? 'free' : p.method,
        email: p.email,
        provider: free ? null : 'stripe',
        hold: toIso(holdExpires),
        now: toIso(now),
        code: free ? newPickupCode() : null,
        paid_at: free ? toIso(now) : null,
      },
    );
    return { ...l, amount, free };
  });

  if (listing.free) return orderView(await loadOrder(db, orderId));

  try {
    const session = await ctx.gateway.createCheckoutSession({
      orderId,
      title: listing.title,
      description: `${listing.business_name} - pickup`,
      unitAmountSen: listing.amount / p.quantity,
      quantity: p.quantity,
      methods: p.method === 'any' ? SUPPORTED_METHODS : [p.method],
      successUrl: `${ctx.baseUrl}/payment/success?order_id=${orderId}`,
      cancelUrl: `${ctx.baseUrl}/payment/cancel?order_id=${orderId}`,
      expiresAtUnix: Math.floor(holdExpires.getTime() / 1000),
      customerEmail: p.email,
    });
    await db.run(
      'UPDATE orders SET provider_session_id = :sid, checkout_url = :url, updated_at = :now WHERE id = :id',
      { sid: session.id, url: session.url, now: toIso(now), id: orderId },
    );
  } catch (err) {
    await db.tx((t) => releaseOrderTx(t, orderId, 'failed', now));
    throw err instanceof PaymentError ? err : new PaymentError('Could not start the payment');
  }
  return orderView(await loadOrder(db, orderId));
}

async function getOrder(ctx, id) {
  await expireStaleOrders(ctx);
  const row = await loadOrder(ctx.db, id);
  if (!row) throw new OrderError(404, 'order_not_found', 'Order not found');
  return orderView(row);
}

async function acceptOrder(ctx, id) {
  const row = await loadOrder(ctx.db, id);
  if (!row) throw new OrderError(404, 'order_not_found', 'Order not found');
  if (row.status !== 'paid') {
    throw new OrderError(409, 'not_paid', 'Only paid or free orders can be accepted');
  }
  const now = toIso(ctx.now());
  await ctx.db.run(
    "UPDATE orders SET accepted_at = :now, updated_at = :now WHERE id = :id AND status = 'paid' AND accepted_at IS NULL",
    { now, id },
  );
  return orderView(await loadOrder(ctx.db, id));
}

/** Orders a shop needs to act on. `status` is awaiting_shop (default) or accepted. */
async function listShopOrders(ctx, { status = 'awaiting_shop', businessId } = {}) {
  if (!['awaiting_shop', 'accepted'].includes(status)) {
    throw new OrderError(400, 'invalid_query', 'status must be awaiting_shop or accepted');
  }
  if (businessId !== undefined && (!Number.isInteger(businessId) || businessId < 1)) {
    throw new OrderError(400, 'invalid_query', 'business_id must be a whole number');
  }
  const rows = await ctx.db.all(
    `SELECT o.*, l.title AS listing_title, l.pickup_start, l.pickup_end, b.name AS business_name
     FROM orders o
     JOIN listings l ON l.id = o.listing_id
     JOIN businesses b ON b.id = l.business_id
     WHERE o.status = 'paid'
       AND (o.accepted_at IS NOT NULL) = CAST(:accepted AS BOOLEAN)
       AND (CAST(:bid AS INTEGER) IS NULL OR b.id = CAST(:bid AS INTEGER))
     ORDER BY o.paid_at ASC
     LIMIT 100`,
    { accepted: status === 'accepted', bid: businessId ?? null },
  );
  // The pickup code is for the buyer to show at the counter, so it is not listed here.
  return rows.map((r) => ({ ...orderView(r), pickup_code: null }));
}

async function cancelOrder(ctx, id) {
  const row = await loadOrder(ctx.db, id);
  if (!row) throw new OrderError(404, 'order_not_found', 'Order not found');

  if (row.status === 'pending') {
    await ctx.db.tx((t) => releaseOrderTx(t, id, 'cancelled', ctx.now()));
    if (row.provider_session_id && ctx.gateway) {
      ctx.gateway.expireCheckoutSession(row.provider_session_id).catch(() => {});
    }
  } else if (!['cancelled', 'expired', 'failed'].includes(row.status)) {
    throw new OrderError(409, 'cannot_cancel', 'A paid order cannot be cancelled here');
  }
  return orderView(await loadOrder(ctx.db, id));
}


async function findOrderForSession(db, session) {
  const id = session.client_reference_id || session.metadata?.order_id;
  return id ? db.get('SELECT * FROM orders WHERE id = :id', { id }) : undefined;
}

async function setPaymentRef(db, orderId, ref) {
  if (ref) await db.run('UPDATE orders SET provider_payment_ref = :ref WHERE id = :id', { ref, id: orderId });
}

async function markRefundRequired(db, order, ref, now) {
  if (order.status === 'pending') {
    await releaseOrderTx(db, order.id, 'refund_required', now);
  } else {
    await db.run("UPDATE orders SET status = 'refund_required', updated_at = :now WHERE id = :id", {
      now: toIso(now),
      id: order.id,
    });
  }
  await setPaymentRef(db, order.id, ref);
  return { result: 'processed', refund: ref ? { orderId: order.id, paymentIntent: ref } : null };
}

async function onPaid(db, session, now) {
  const order = await findOrderForSession(db, session);
  if (!order) return { result: 'ignored' };
  const ref = typeof session.payment_intent === 'string' ? session.payment_intent : null;

  if (session.amount_total !== order.amount_sen || String(session.currency).toLowerCase() !== order.currency) {
    console.error(`AMOUNT MISMATCH on order ${order.id}: expected ${order.amount_sen}, got ${session.amount_total}`);
    return markRefundRequired(db, order, ref, now);
  }

  const markPaid = () =>
    db.run(
      `UPDATE orders SET status = 'paid', pickup_code = :code, paid_at = :now, updated_at = :now,
         provider_payment_ref = COALESCE(CAST(:ref AS TEXT), provider_payment_ref)
       WHERE id = :id`,
      { code: newPickupCode(), now: toIso(now), ref, id: order.id },
    );

  switch (order.status) {
    case 'pending':
      await markPaid();
      return { result: 'processed' };
    case 'paid':
    case 'refunded':
    case 'refund_required':
      return { result: 'processed' };
    default: {
      const took = await db.run(
        `UPDATE listings SET quantity = quantity - :q
         WHERE id = :lid AND quantity >= :q AND expiry_at > :now`,
        { q: order.quantity, lid: order.listing_id, now: toIso(now) },
      );
      if (took.changes === 1) {
        await markPaid();
        return { result: 'processed' };
      }
      return markRefundRequired(db, order, ref, now); 
    }
  }
}

async function onNotPaid(db, session, newStatus, now) {
  const order = await findOrderForSession(db, session);
  if (!order) return { result: 'ignored' };
  await releaseOrderTx(db, order.id, newStatus, now);
  return { result: 'processed' };
}

async function applyStripeEvent(db, event, now) {
  const session = event.data?.object;
  if (!session) return { result: 'ignored' };
  switch (event.type) {
    case 'checkout.session.completed': {
      if (session.payment_status === 'paid') return onPaid(db, session, now);
      const order = await findOrderForSession(db, session);
      if (order && typeof session.payment_intent === 'string') await setPaymentRef(db, order.id, session.payment_intent);
      return { result: 'processed' };
    }
    case 'checkout.session.async_payment_succeeded':
      return onPaid(db, session, now);
    case 'checkout.session.async_payment_failed':
      return onNotPaid(db, session, 'failed', now);
    case 'checkout.session.expired':
      return onNotPaid(db, session, 'expired', now);
    default:
      return { result: 'ignored' };
  }
}

async function handleWebhookEvent(ctx, event) {
  if (!event || typeof event.id !== 'string' || typeof event.type !== 'string') {
    throw new OrderError(400, 'invalid_event', 'Malformed event');
  }
  const now = ctx.now();
  let outcome = { result: 'duplicate' };

  await ctx.db.tx(async (t) => {
    const inserted = await t.run(
      `INSERT INTO webhook_events (event_id, type, received_at) VALUES (:id, :type, :at)
       ON CONFLICT (event_id) DO NOTHING`,
      { id: event.id, type: event.type, at: toIso(now) },
    );
    if (inserted.changes === 1) outcome = await applyStripeEvent(t, event, now);
  });

  if (outcome.refund) await issueRefund(ctx, outcome.refund); 
  return outcome.result;
}

module.exports = {
  ORDER_SCHEMA,
  migrateOrderSchema,
  MAX_QUANTITY_PER_ORDER,
  OrderError,
  createOrder,
  getOrder,
  cancelOrder,
  acceptOrder,
  listShopOrders,
  expireStaleOrders,
  handleWebhookEvent,
};
