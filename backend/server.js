'use strict';

try {
  require('dotenv').config(); // reads DATABASE_URL etc. from backend/.env when dotenv is installed
} catch {}

const http = require('node:http');
const crypto = require('node:crypto');
const { openDatabase } = require('./database');
const catalog = require('./catalog');
const orders = require('./orders');
const impact = require('./impact');
const charities = require('./charities');
const { createGeocoder } = require('./geocode');
const { seedDemoDataIfEmpty } = require('./seed');
const { gatewayFromEnv, PaymentError, WebhookSignatureError } = require('./payments');

const MAX_BODY_BYTES = 100 * 1024;

function readBody(req) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', (chunk) => {
      size += chunk.length;
      if (size > MAX_BODY_BYTES) {
        reject(new orders.OrderError(413, 'payload_too_large', 'Request body too large'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => resolve(Buffer.concat(chunks).toString('utf8')));
    req.on('error', reject);
  });
}

function resultPage(kind, orderId) {
  const safeId = String(orderId || '').replace(/[^a-z0-9_]/gi, '');
  const ok = kind === 'success';
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>${ok ? 'Payment received' : 'Payment cancelled'}</title>
<style>body{margin:0;font-family:system-ui,sans-serif;background:#fbf7ee;color:#16301f;display:grid;place-items:center;min-height:100vh;padding:24px}
.card{background:#fff;border:1px solid #e6e0cf;border-radius:24px;padding:32px;max-width:380px;text-align:center}
h1{margin:0 0 8px;font-size:24px}p{color:#6b7a6f;line-height:1.5}code{background:#f1ecd9;border-radius:8px;padding:2px 8px}</style></head>
<body><div class="card"><h1>${ok ? 'Thank you!' : 'Payment cancelled'}</h1>
<p>${ok ? 'Your payment is being confirmed. Go back to the SapuHabis app to see your pickup code.' : 'No money was taken. Go back to the SapuHabis app to try again.'}</p>
${safeId ? `<p>Order <code>${safeId}</code></p>` : ''}</div></body></html>`;
}

async function createApp({
  databaseUrl = process.env.DATABASE_URL,
  schema, // optional: keep all tables in one Postgres schema (the tests use this)
  now = () => new Date(),
  seed = true,
  gateway = gatewayFromEnv(),
  publicBaseUrl = process.env.PUBLIC_BASE_URL || `http://localhost:${process.env.PORT || 8000}`,
  holdMinutes = Number(process.env.ORDER_HOLD_MINUTES || 30), 
  shopKey = process.env.SHOP_API_KEY || '',
  geocoder = createGeocoder(),
} = {}) {
  const db = await openDatabase({ connectionString: databaseUrl, schema });
  await db.exec(catalog.SCHEMA);
  await db.exec(orders.ORDER_SCHEMA);
  await db.exec(charities.CHARITY_SCHEMA);
  await catalog.migrateCatalogSchema(db);
  await orders.migrateOrderSchema(db);
  if (seed) await seedDemoDataIfEmpty(db, now());

  const ctx = { db, gateway, geocoder, now, holdMinutes, shopKey, baseUrl: publicBaseUrl.replace(/\/+$/, '') };
  const corsOrigin = process.env.CORS_ORIGIN || '*';

  // Shops prove who they are with a shared key in the X-Shop-Key header.
  // This is a stop-gap until shops have their own logins.
  const requireShopKey = (req) => {
    if (!shopKey) {
      throw new orders.OrderError(503, 'shop_api_not_configured', 'Set SHOP_API_KEY on the server to enable shop actions');
    }
    const given = Buffer.from(String(req.headers['x-shop-key'] || ''));
    const want = Buffer.from(shopKey);
    if (given.length !== want.length || !crypto.timingSafeEqual(given, want)) {
      throw new orders.OrderError(401, 'invalid_shop_key', 'Missing or wrong shop key');
    }
  };

  const handler = async (req, res) => {
    const send = (status, body, contentType = 'application/json; charset=utf-8') => {
      const text = contentType.startsWith('application/json') ? JSON.stringify(body) : body;
      res.writeHead(status, {
        'Content-Type': contentType,
        'Content-Length': Buffer.byteLength(text),
        'Access-Control-Allow-Origin': corsOrigin,
      });
      res.end(text);
    };

    try {
      if (req.method === 'OPTIONS') {
        res.writeHead(204, {
          'Access-Control-Allow-Origin': corsOrigin,
          'Access-Control-Allow-Methods': 'GET, POST, PUT, OPTIONS',
          'Access-Control-Allow-Headers': 'Content-Type, X-Shop-Key, X-Charity-Token',
        });
        return res.end();
      }

      const url = new URL(req.url, 'http://localhost');
      const path = url.pathname.replace(/\/+$/, '') || '/';

      if (req.method === 'POST') {
        if (path === '/api/webhooks/stripe') {
          if (!gateway) return send(503, { error: 'payments_not_configured' });
          const raw = await readBody(req); 
          const event = gateway.verifyWebhook(raw, req.headers['stripe-signature'], { now: now().getTime() });
          const result = await orders.handleWebhookEvent(ctx, event);
          return send(200, { received: true, result });
        }
        if (path === '/api/charities') {
          let body;
          try {
            body = JSON.parse((await readBody(req)) || '{}');
          } catch (err) {
            if (err instanceof orders.OrderError) throw err;
            return send(400, { error: 'invalid_json', message: 'Request body is not valid JSON' });
          }
          return send(201, await charities.createCharity(ctx, body));
        }
        if (path === '/api/orders') {
          let body;
          try {
            body = JSON.parse((await readBody(req)) || '{}');
          } catch (err) {
            if (err instanceof orders.OrderError) throw err;
            return send(400, { error: 'invalid_json', message: 'Request body is not valid JSON' });
          }
          return send(201, await orders.createOrder(ctx, body));
        }
        const cancel = path.match(/^\/api\/orders\/(ord_[a-f0-9]+)\/cancel$/);
        if (cancel) return send(200, await orders.cancelOrder(ctx, cancel[1]));
        const accept = path.match(/^\/api\/orders\/(ord_[a-f0-9]+)\/accept$/);
        if (accept) {
          requireShopKey(req);
          return send(200, await orders.acceptOrder(ctx, accept[1]));
        }
        return send(404, { error: 'not_found' });
      }

      const readJson = async () => {
        try {
          return JSON.parse((await readBody(req)) || '{}');
        } catch (err) {
          if (err instanceof orders.OrderError) throw err;
          throw new orders.OrderError(400, 'invalid_json', 'Request body is not valid JSON');
        }
      };
      const charityPath = path.match(/^\/api\/charities\/(chr_[a-f0-9]{16})$/);

      if (req.method === 'PUT') {
        if (charityPath) {
          return send(200, await charities.updateCharity(ctx, charityPath[1], req.headers['x-charity-token'], await readJson()));
        }
        return send(404, { error: 'not_found' });
      }

      if (req.method !== 'GET') return send(405, { error: 'method_not_allowed' });

      if (charityPath) {
        return send(200, await charities.getCharity(ctx, charityPath[1], req.headers['x-charity-token']));
      }

      if (path === '/api/health') return send(200, { status: 'ok' });

      if (path === '/payment/success' || path === '/payment/cancel') {
        const kind = path.endsWith('success') ? 'success' : 'cancel';
        return send(200, resultPage(kind, url.searchParams.get('order_id')), 'text/html; charset=utf-8');
      }

      if (path === '/api/impact/summary') {
        return send(200, await impact.impactSummary(ctx, impact.parseImpactParams(url.searchParams)));
      }

      if (path === '/api/shop/orders') {
        requireShopKey(req);
        const bid = url.searchParams.get('business_id');
        return send(200, {
          orders: await orders.listShopOrders(ctx, {
            status: url.searchParams.get('status') || undefined,
            businessId: bid === null ? undefined : Number(bid),
          }),
        });
      }

      const order = path.match(/^\/api\/orders\/(ord_[a-f0-9]+)$/);
      if (order) return send(200, await orders.getOrder(ctx, order[1]));

      if (path === '/api/catalog') {
        const params = catalog.parseCatalogParams(url.searchParams);
        return send(200, await catalog.searchCatalog(db, params, now()));
      }
      if (path === '/api/catalog/facets') return send(200, await catalog.facets(db, now()));

      const detail = path.match(/^\/api\/catalog\/(\d+)$/);
      if (detail) {
        const params = catalog.parseCatalogParams(url.searchParams);
        const item = await catalog.listingDetail(db, Number(detail[1]), params, now());
        return item ? send(200, item) : send(404, { error: 'not_found' });
      }
      return send(404, { error: 'not_found' });
    } catch (err) {
      if (err instanceof catalog.QueryError) {
        return send(400, { error: 'invalid_query', details: err.details });
      }
      if (err instanceof orders.OrderError) {
        return send(err.status, { error: err.code, message: err.message, ...(err.details ? { details: err.details } : {}) });
      }
      if (err instanceof PaymentError) {
        return send(err.status, { error: err.code, message: err.message });
      }
      if (err instanceof WebhookSignatureError) {
        return send(400, { error: 'invalid_signature' });
      }
      console.error(err);
      return send(500, { error: 'server_error' });
    }
  };

  return { handler, db, ctx, close: () => db.close() };
}

async function main() {
  const app = await createApp();
  const port = Number(process.env.PORT || 8000);
  if (!app.ctx.gateway) {
    console.warn('STRIPE_SECRET_KEY is not set: free donations work, paid orders return 503.');
  }
  setInterval(() => {
    orders.expireStaleOrders(app.ctx).catch((err) => console.error('sweeper:', err.message));
  }, 60 * 1000).unref();

  http.createServer(app.handler).listen(port, '0.0.0.0', () => {
    console.log(`SapuHabis API listening on http://0.0.0.0:${port}`);
  });
}

if (require.main === module) {
  main().catch((err) => {
    console.error('Could not start the server:', err.message);
    process.exit(1);
  });
}

module.exports = { createApp };
