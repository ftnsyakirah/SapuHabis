'use strict';

const { toIso } = require('./catalog');
const { OrderError } = require('./orders');

/**
 * Impact figures are ESTIMATES built from paid orders. Change the two factors with
 * IMPACT_KG_PER_MEAL and IMPACT_KGCO2E_PER_KG if your university or partner uses other values.
 *  - 1 meal = 0.5 kg of food (a common food-bank planning figure; US food banks use about 0.54 kg).
 *  - 1 kg of food kept out of the bin avoids about 2.5 kg CO2e (typical whole-chain food-waste factor).
 */
const KG_PER_MEAL = Number(process.env.IMPACT_KG_PER_MEAL) || 0.5;
const KGCO2E_PER_KG = Number(process.env.IMPACT_KGCO2E_PER_KG) || 2.5;

/** Weight of one unit (one box / pack) when the shop did not enter listings.unit_weight_kg. */
const DEFAULT_UNIT_KG = {
  bakery: 0.5,
  meals: 0.4,
  produce: 1.0,
  beverages: 1.0,
  dairy: 1.0,
  frozen: 1.0,
  desserts: 0.6,
  pantry: 1.2,
};
const FALLBACK_UNIT_KG = 0.5;

const unitKgSql =
  'COALESCE(l.unit_weight_kg, CASE LOWER(l.category) ' +
  Object.entries(DEFAULT_UNIT_KG)
    .map(([name, kg]) => `WHEN '${name}' THEN ${kg}`)
    .join(' ') +
  ` ELSE ${FALLBACK_UNIT_KG} END)`;

const round = (value, places) => {
  const f = 10 ** places;
  return Math.round(value * f) / f;
};

function parseImpactParams(searchParams) {
  const errors = [];
  const whole = (name, lo, hi) => {
    const raw = searchParams.get(name);
    if (raw === null || raw.trim() === '') return null;
    if (!/^\d+$/.test(raw.trim()) || Number(raw) < lo || Number(raw) > hi) {
      errors.push(`${name} must be a whole number from ${lo} to ${hi}`);
      return null;
    }
    return Number(raw);
  };
  const days = whole('days', 1, 3650);
  const businessId = whole('business_id', 1, 2147483647);
  if (errors.length) throw new OrderError(400, 'invalid_query', errors.join('; '), errors);
  return { days, businessId };
}

/** Totals for the four executive widgets. Counts paid orders (free donations included). */
async function impactSummary(ctx, { days = null, businessId = null } = {}) {
  const now = ctx.now();
  const since = days === null ? null : toIso(new Date(now.getTime() - days * 24 * 3600 * 1000));

  const row = await ctx.db.get(
    `SELECT CAST(COUNT(*) AS INTEGER) AS orders,
            COALESCE(SUM(o.quantity * ${unitKgSql}), 0) AS kg,
            COALESCE(SUM(CASE WHEN l.listing_type = 'donation' THEN o.quantity * ${unitKgSql} ELSE 0 END), 0) AS donated_kg,
            CAST(COALESCE(SUM(o.amount_sen), 0) AS DOUBLE PRECISION) AS revenue_sen
     FROM orders o
     JOIN listings l ON l.id = o.listing_id
     WHERE o.status = 'paid'
       AND (CAST(:since AS TEXT) IS NULL OR o.paid_at >= CAST(:since AS TEXT))
       AND (CAST(:bid AS INTEGER) IS NULL OR l.business_id = CAST(:bid AS INTEGER))`,
    { since, bid: businessId },
  );

  const kg = Number(row.kg);
  return {
    period: { days, since },
    business_id: businessId,
    food_waste_prevented_kg: round(kg, 1),
    meals_secured: Math.floor(kg / KG_PER_MEAL),
    revenue_recovered_rm: round(row.revenue_sen / 100, 2),
    carbon_emissions_saved_tco2e: round((kg * KGCO2E_PER_KG) / 1000, 3),
    donated_kg: round(Number(row.donated_kg), 1),
    orders_counted: row.orders,
    assumptions: {
      basis: 'paid orders, estimated weights',
      kg_per_meal: KG_PER_MEAL,
      kgco2e_per_kg_food: KGCO2E_PER_KG,
    },
  };
}

module.exports = { impactSummary, parseImpactParams, KG_PER_MEAL, KGCO2E_PER_KG };
