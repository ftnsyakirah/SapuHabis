'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const http = require('node:http');
const os = require('node:os');
const fs = require('node:fs');
const path = require('node:path');

const { createApp } = require('../server');
const { StripeGateway, signWebhookPayload } = require('../payments');
const { toIso, rmToSen, encodeTags } = require('../catalog');

const START = new Date('2026-11-26T12:00:00Z');
const SECRET = 'whsec_test_secret';
const KEY = 'shop-secret-key';

const json = (status, body) => new Response(JSON.stringify(body), { status });
const fakeFetch = async (url) => {
  const p = new URL(url).pathname;
  if (p === '/v1/checkout/sessions') return json(200, { id: 'cs_test_1', url: 'https://checkout.stripe.test/cs_test_1' });
  return json(200, {});
};

async function startApi({ shopKey = KEY, dbPath } = {}) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sapuhabis-shop-'));
  const gateway = new StripeGateway({ secretKey: 'sk_test_x', webhookSecret: SECRET, fetchImpl: fakeFetch });
  const clock = { now: START };
  const app = createApp({
    dbPath: dbPath || path.join(dir, 'shop.db'),
    now: () => clock.now,
    seed: false,
    gateway,
    publicBaseUrl: 'https://api.sapuhabis.test',
    shopKey,
  });
  if (!dbPath) {
    app.db.prepare("INSERT INTO businesses VALUES (1, 'Aeon Skudai', 'Skudai', 1.5, 103.6)").run();
    app.db.prepare("INSERT INTO businesses VALUES (2, 'Mydin', 'Iskandar', 1.6, 103.7)").run();
    const add = app.db.prepare(
      `INSERT INTO listings (id, business_id, title, description, category, price_sen, original_price_sen,
         quantity, expiry_at, tags, listing_type, created_at)
       VALUES (?, ?, ?, '', 'bakery', ?, ?, 10, ?, ?, ?, ?)`,
    );
    const exp = toIso(new Date(START.getTime() + 5 * 3600 * 1000));
    add.run(1, 1, 'Free Bread', 0, 1000, exp, encodeTags([]), 'donation', toIso(START));
    add.run(2, 1, 'Paid Milk', rmToSen(5), rmToSen(10), exp, encodeTags([]), 'sale', toIso(START));
    add.run(3, 2, 'Free Rice', 0, 1000, exp, encodeTags([]), 'donation', toIso(START));
  }
  const server = http.createServer(app.handler);
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  const base = `http://127.0.0.1:${server.address().port}`;
  const api = {
    base,
    clock,
    db: app.db,
    async call(method, p, { body, headers } = {}) {
      const res = await fetch(base + p, {
        method,
        headers: { 'Content-Type': 'application/json', ...headers },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      const text = await res.text();
      let data; try { data = JSON.parse(text); } catch { data = text; }
      return { status: res.status, body: data };
    },
    order: (body) => api.call('POST', '/api/orders', { body }),
    accept: (id, headers = { 'X-Shop-Key': KEY }) => api.call('POST', `/api/orders/${id}/accept`, { headers }),
    shopOrders: (qs = '', headers = { 'X-Shop-Key': KEY }) => api.call('GET', `/api/shop/orders${qs}`, { headers }),
    async close() {
      await new Promise((r) => server.close(r));
      app.close();
      fs.rmSync(dir, { recursive: true, force: true });
    },
  };
  return api;
}

function withApi(name, fn, options) {
  test(name, async () => {
    const api = await startApi(options);
    try { await fn(api); } finally { await api.close(); }
  });
}

// The webhook must be sent as the exact signed bytes, so send it with fetch directly.
async function payOrder(api, order) {
  const body = JSON.stringify({
    id: `evt_${order.id}`, type: 'checkout.session.completed',
    data: { object: { id: 'cs_test_1', client_reference_id: order.id, payment_status: 'paid',
      amount_total: rmToSen(order.amount), currency: 'myr', payment_intent: 'pi_1' } },
  });
  const sig = signWebhookPayload(SECRET, body, Math.floor(START.getTime() / 1000));
  const res = await fetch(`${api.base}/api/webhooks/stripe`, { method: 'POST', headers: { 'Stripe-Signature': sig }, body });
  return res.status;
}

withApi('a free order starts as awaiting the shop', async (api) => {
  const res = await api.order({ listing_id: 1, quantity: 2 });
  assert.equal(res.status, 201);
  assert.equal(res.body.status, 'paid');
  assert.equal(res.body.shop_status, 'awaiting_shop');
  assert.equal(res.body.accepted_at, null);
  assert.match(res.body.pickup_code, /^[A-Z0-9]{6}$/);
});

withApi('accepting needs the shop key', async (api) => {
  const order = (await api.order({ listing_id: 1 })).body;
  assert.equal((await api.accept(order.id, {})).status, 401);
  assert.equal((await api.accept(order.id, { 'X-Shop-Key': 'wrong' })).status, 401);
  assert.equal((await api.accept(order.id, { 'X-Shop-Key': KEY + 'x' })).status, 401);
  const view = (await api.call('GET', `/api/orders/${order.id}`)).body;
  assert.equal(view.shop_status, 'awaiting_shop'); // nothing changed
});

withApi('shop actions are switched off when no key is configured', async (api) => {
  const order = (await api.order({ listing_id: 1 })).body;
  const res = await api.accept(order.id, { 'X-Shop-Key': '' });
  assert.equal(res.status, 503);
  assert.equal(res.body.error, 'shop_api_not_configured');
  assert.equal((await api.shopOrders('', {})).status, 503);
}, { shopKey: '' });

withApi('the shop accepting an order turns it to accepted, and doing it twice changes nothing', async (api) => {
  const order = (await api.order({ listing_id: 1 })).body;
  const first = await api.accept(order.id);
  assert.equal(first.status, 200);
  assert.equal(first.body.shop_status, 'accepted');
  assert.equal(first.body.accepted_at, '2026-11-26T12:00:00Z');
  api.clock.now = new Date(START.getTime() + 60 * 1000); // one minute later
  const second = await api.accept(order.id);
  assert.equal(second.status, 200);
  assert.equal(second.body.accepted_at, '2026-11-26T12:00:00Z');
});

withApi('an unknown order cannot be accepted', async (api) => {
  const res = await api.accept('ord_' + 'a'.repeat(24));
  assert.equal(res.status, 404);
});

withApi('an unpaid order cannot be accepted until it has been paid', async (api) => {
  const order = (await api.order({ listing_id: 2 })).body;
  assert.equal(order.status, 'pending');
  assert.equal(order.shop_status, null);
  const early = await api.accept(order.id);
  assert.equal(early.status, 409);
  assert.equal(early.body.error, 'not_paid');

  assert.equal(await payOrder(api, order), 200);
  const paid = (await api.call('GET', `/api/orders/${order.id}`)).body;
  assert.equal(paid.status, 'paid');
  assert.equal(paid.shop_status, 'awaiting_shop');
  assert.equal((await api.accept(order.id)).body.shop_status, 'accepted');
});

withApi('the shop list shows what is waiting, filters by shop and hides the pickup code', async (api) => {
  const a = (await api.order({ listing_id: 1 })).body; // Aeon
  const b = (await api.order({ listing_id: 3 })).body; // Mydin
  await api.order({ listing_id: 2 });                  // unpaid, must not be listed

  const all = (await api.shopOrders()).body.orders;
  assert.deepEqual(all.map((o) => o.id).sort(), [a.id, b.id].sort());
  assert.ok(all.every((o) => o.pickup_code === null));

  const aeon = (await api.shopOrders('?business_id=1')).body.orders;
  assert.deepEqual(aeon.map((o) => o.id), [a.id]);

  await api.accept(a.id);
  assert.deepEqual((await api.shopOrders()).body.orders.map((o) => o.id), [b.id]);
  assert.deepEqual((await api.shopOrders('?status=accepted')).body.orders.map((o) => o.id), [a.id]);

  assert.equal((await api.shopOrders('', {})).status, 401);
  assert.equal((await api.shopOrders('?status=nope')).status, 400);
  assert.equal((await api.shopOrders('?business_id=abc')).status, 400);
});

test('a database created before accepted_at existed is upgraded and keeps its orders', async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sapuhabis-migrate-'));
  const dbPath = path.join(dir, 'old.db');
  // First start creates the current schema; then simulate the old one by dropping the column.
  const first = createApp({ dbPath, seed: false, gateway: null, shopKey: KEY });
  first.db.prepare("INSERT INTO businesses VALUES (1, 'Aeon', 'x', 1, 1)").run();
  first.db.prepare(
    `INSERT INTO listings (id, business_id, title, category, price_sen, original_price_sen, quantity, expiry_at, listing_type, created_at)
     VALUES (1, 1, 'Bread', 'bakery', 0, 500, 5, '2099-01-01T00:00:00Z', 'donation', '2026-01-01T00:00:00Z')`,
  ).run();
  first.db.prepare(
    `INSERT INTO orders (id, listing_id, quantity, unit_price_sen, amount_sen, status, requested_method, hold_expires_at, created_at, updated_at)
     VALUES ('ord_aaaaaaaaaaaaaaaaaaaaaaaa', 1, 1, 0, 0, 'paid', 'free', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z', '2026-01-01T00:00:00Z')`,
  ).run();
  first.db.exec('ALTER TABLE orders DROP COLUMN accepted_at');
  assert.ok(!first.db.prepare('PRAGMA table_info(orders)').all().some((c) => c.name === 'accepted_at'));
  first.close();

  const second = createApp({ dbPath, seed: false, gateway: null, shopKey: KEY });
  assert.ok(second.db.prepare('PRAGMA table_info(orders)').all().some((c) => c.name === 'accepted_at'));
  assert.equal(second.db.prepare('SELECT COUNT(*) AS n FROM orders').get().n, 1);
  second.close();
  fs.rmSync(dir, { recursive: true, force: true });
});
