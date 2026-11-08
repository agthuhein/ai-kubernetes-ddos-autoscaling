export const config = {
  port: Number(process.env.PORT ?? 8080), // API
  managementPort: Number(process.env.MANAGEMENT_PORT ?? 9090), // health + metrics

  db: {
    host: process.env.DB_HOST ?? 'localhost',
    port: Number(process.env.DB_PORT ?? 3307),
    database: process.env.DB_NAME ?? 'users',
    user: process.env.DB_USER ?? 'users_svc',
    password: process.env.DB_PASSWORD ?? 'users_dev_pw',
    connectionLimit: Number(process.env.DB_POOL_SIZE ?? 10),
  },

  jwt: {
    secret:
      process.env.JWT_SECRET ?? 'dev-only-jwt-secret-change-me-0123456789',
    expiresInSeconds: 30 * 60, // 30 minutes
  },

  // bcrypt cost: 10 = ~50-100 ms per hash. Deliberately CPU-heavy (login flood target).
  bcryptRounds: Number(process.env.BCRYPT_ROUNDS ?? 10),
};
