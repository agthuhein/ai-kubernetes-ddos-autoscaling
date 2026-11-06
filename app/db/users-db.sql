-- SeatSurge - user-service database

-- 1. Schema + service user (dev password; Kubernetes will use a Secret later)
DROP DATABASE IF EXISTS users;
CREATE DATABASE users CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE USER IF NOT EXISTS 'users_svc'@'%' IDENTIFIED BY 'users_dev_pw';
GRANT SELECT, INSERT, UPDATE, DELETE ON users.* TO 'users_svc'@'%';
FLUSH PRIVILEGES;

USE users;

-- 2. Table
CREATE TABLE user_account (
  id            BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
  email         VARCHAR(190) NOT NULL,
  password_hash VARCHAR(100) NOT NULL,      -- bcrypt hash, never the plain password
  name          VARCHAR(100) NOT NULL,
  created_at    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT uq_user_email UNIQUE (email)
);

-- 3. Dummy data: 1000 users  user1@seatsurge.test ... user1000@seatsurge.test
--    All share the same test password: SeatSurge#2026
--    (the hash below is bcrypt, cost 10, of that password)
--    k6 uses these accounts to log in and book tickets.
SET SESSION cte_max_recursion_depth = 2000;

INSERT INTO user_account (email, password_hash, name)
WITH RECURSIVE seq (n) AS (
  SELECT 1
  UNION ALL
  SELECT n + 1 FROM seq WHERE n < 1000
)
SELECT CONCAT('user', n, '@seatsurge.test'),
       '$2b$10$uokaZGMY/xjmfjWNFNIsOeGhS1I8RLQZA0yfVtUVuFj8/vngUZUP6',
       CONCAT('Test User ', n)
FROM seq;

-- 4. Check
SELECT COUNT(*) AS users FROM user_account;
SELECT id, email, name FROM user_account ORDER BY id LIMIT 3;
