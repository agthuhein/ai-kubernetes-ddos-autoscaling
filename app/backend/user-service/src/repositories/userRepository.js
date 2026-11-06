import { pool } from '../db.js';

export async function findByEmail(email) {
  const [rows] = await pool.query(
    'SELECT id, email, password_hash, name, created_at FROM user_account WHERE email = ?',
    [email],
  );
  return rows[0] ?? null;
}

export async function findById(id) {
  const [rows] = await pool.query(
    'SELECT id, email, name, created_at FROM user_account WHERE id = ?',
    [id],
  );
  return rows[0] ?? null;
}
export async function create({ email, passwordHash, name }) {
  const [result] = await pool.query(
    'INSERT INTO user_account (email, password_hash, name) VALUES (?, ?, ?)',
    [email, passwordHash, name],
  );
  return findById(result.insertId);
}
