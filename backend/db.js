'use strict';

const { Pool } = require('pg');

/**
 * Turns `:name` placeholders into Postgres `$1, $2 ...` and returns the matching values.
 * Quoted text ('...') and `::` casts are left alone. Using the same name twice reuses one value.
 */
function toPositional(sql, args = {}) {
  const values = [];
  const index = new Map();
  const text = sql.replace(/'(?:[^']|'')*'|::|:([A-Za-z_]\w*)/g, (match, name) => {
    if (name === undefined) return match;
    if (!(name in args)) throw new Error(`Missing SQL parameter :${name}`);
    if (!index.has(name)) {
      values.push(args[name]);
      index.set(name, values.length);
    }
    return `$${index.get(name)}`;
  });
  return { text, values };
}

/** Small helper API over a pg Pool or a single pg client (inside a transaction). */
class Queryable {
  constructor(target) {
    this.target = target;
  }

  /** All rows. */
  async all(sql, args) {
    const { text, values } = toPositional(sql, args);
    return (await this.target.query(text, values)).rows;
  }

  /** First row, or undefined. */
  async get(sql, args) {
    return (await this.all(sql, args))[0];
  }

  /** For INSERT / UPDATE / DELETE: returns { changes } = number of rows touched. */
  async run(sql, args) {
    const { text, values } = toPositional(sql, args);
    const result = await this.target.query(text, values);
    return { changes: result.rowCount };
  }

  /** One or more statements with no parameters (schema setup). */
  async exec(sql) {
    await this.target.query(sql);
  }
}

class Database extends Queryable {
  constructor(pool, schema) {
    super(pool);
    this.pool = pool;
    this.schema = schema;
  }

  /** Runs fn(t) inside BEGIN/COMMIT on one connection; rolls back if fn throws. Use `t`, not `db`, inside. */
  async tx(fn) {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const result = await fn(new Queryable(client));
      await client.query('COMMIT');
      return result;
    } catch (err) {
      try {
        await client.query('ROLLBACK');
      } catch {}
      throw err;
    } finally {
      client.release();
    }
  }

  /** Test helper: removes everything in this database's private schema. */
  async dropSchema() {
    if (this.schema) await this.exec(`DROP SCHEMA IF EXISTS "${this.schema}" CASCADE`);
  }

  close() {
    return this.pool.end();
  }
}

/**
 * Connects to PostgreSQL. `schema` is optional: when set, all tables live in that schema
 * (used by the tests so every test gets an empty database of its own).
 */
async function openDatabase({ connectionString, schema, max = 10 } = {}) {
  if (!connectionString) {
    throw new Error(
      'DATABASE_URL is not set. Example: postgres://postgres:yourpassword@localhost:5432/sapuhabis',
    );
  }
  if (schema !== undefined && !/^[a-z_][a-z0-9_]*$/.test(schema)) {
    throw new Error('schema must be lowercase letters, digits and underscores');
  }
  const pool = new Pool({
    connectionString,
    max,
    ...(schema ? { options: `-c search_path=${schema}` } : {}),
  });
  pool.on('error', (err) => console.error('postgres pool error:', err.message));
  const db = new Database(pool, schema);
  if (schema) await db.exec(`CREATE SCHEMA IF NOT EXISTS "${schema}"`);
  return db;
}

module.exports = { openDatabase, toPositional, Database, Queryable };
