import mysql from 'mysql2/promise';
import { config } from './config.js';

// One connection pool for the whole service (re-uses DB connections).
export const pool = mysql.createPool({
  host: config.db.host,
  port: config.db.port,
  database: config.db.database,
  user: config.db.user,
  password: config.db.password,
  connectionLimit: config.db.connectionLimit,
  connectTimeout: 3000,        // fail fast (3 s) instead of hanging
  timezone: 'Z',               // store and read times as UTC
});

// Used by the readiness check: can we reach the database?
export async function pingDatabase() {
  await pool.query('SELECT 1');
}
