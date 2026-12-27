'use strict';

const { Pool } = require('pg');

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

class Queryable {
  constructor(target) {
    this.target = target;
  }

  async all(sql, args) {
    const { text, values } = toPositional(sql, args);
    return (await this.target.query(text, values)).rows;
  }

  async get(sql, args) {
    return (await this.all(sql, args))[0];
  }

  async run(sql, args) {
    const { text, values } = toPositional(sql, args);
    const result = await this.target.query(text, values);
    return { changes: result.rowCount };
  }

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

  async dropSchema() {
    if (this.schema) await this.exec(`DROP SCHEMA IF EXISTS "${this.schema}" CASCADE`);
  }

  close() {
    return this.pool.end();
  }
}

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
