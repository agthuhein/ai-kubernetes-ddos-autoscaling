-- SeatSurge - booking-service database

-- 1. Schema + service user (dev password; Kubernetes uses a Secret)
DROP DATABASE IF EXISTS bookings;
CREATE DATABASE bookings CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE USER IF NOT EXISTS 'bookings_svc'@'%' IDENTIFIED BY 'bookings_dev_pw';
GRANT SELECT, INSERT, UPDATE, DELETE ON bookings.* TO 'bookings_svc'@'%';
FLUSH PRIVILEGES;

USE bookings;

-- 2. Table
--    user_id and event_id point to the other services' data. There is NO
--    foreign key: in microservices each service owns its own database, so
--    the link is only by id (checked by calling the other service).
CREATE TABLE booking (
  id               BIGINT      NOT NULL AUTO_INCREMENT PRIMARY KEY,
  user_id          BIGINT      NOT NULL,
  event_id         BIGINT      NOT NULL,
  quantity         INT         NOT NULL,
  unit_price_cents INT         NOT NULL,       -- price per seat at booking time
  total_cents      INT         NOT NULL,
  status           VARCHAR(20) NOT NULL,       -- CONFIRMED | CANCELLED
  created_at       DATETIME    NOT NULL DEFAULT CURRENT_TIMESTAMP,
  cancelled_at     DATETIME    NULL,
  CONSTRAINT chk_quantity CHECK (quantity BETWEEN 1 AND 10),
  CONSTRAINT chk_status   CHECK (status IN ('CONFIRMED', 'CANCELLED')),
  INDEX idx_booking_user  (user_id, created_at),
  INDEX idx_booking_event (event_id)
);

-- 3. Dummy data: 500 past bookings by users 1-100 for events 1-2000.
--    Sample history only - the seat counts in the events database are not
--    changed by these rows.
SET SESSION cte_max_recursion_depth = 1000;

INSERT INTO booking (user_id, event_id, quantity, unit_price_cents, total_cents,
                     status, created_at, cancelled_at)
WITH RECURSIVE seq (n) AS (
  SELECT 1
  UNION ALL
  SELECT n + 1 FROM seq WHERE n < 500
),
gen AS (
  SELECT n,
         1 + MOD(n * 7, 100)                                         AS user_id,
         1 + MOD(n * 37, 2000)                                       AS event_id,
         1 + MOD(n, 4)                                               AS quantity,
         ELT(1 + MOD(n * 13, 6), 1900, 2900, 3900, 4900, 6900, 8900) AS price,
         TIMESTAMP('2026-10-01 10:00:00') + INTERVAL MOD(n * 53, 30 * 24) HOUR AS booked_at
  FROM seq
)
SELECT user_id, event_id, quantity, price, quantity * price,
       IF(MOD(n, 10) = 3, 'CANCELLED', 'CONFIRMED'),
       booked_at,
       IF(MOD(n, 10) = 3, booked_at + INTERVAL 2 DAY, NULL)
FROM gen;

-- 4. Check
SELECT COUNT(*) AS bookings FROM booking;
SELECT status, COUNT(*) AS count FROM booking GROUP BY status;
SELECT id, user_id, event_id, quantity, total_cents, status FROM booking WHERE user_id = 1 ORDER BY id LIMIT 3;
