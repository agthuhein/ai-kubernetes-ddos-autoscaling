-- =====================================================================
-- SeatSurge - event-service database
-- Creates the schema, the tables and dummy data (10 venues, 2000 events).
-- Run:  mysql -uroot -p < app/db/events-db.sql
-- =====================================================================

-- 1. Schema + service user (dev password; Kubernetes will use a Secret later)
DROP DATABASE IF EXISTS events;
CREATE DATABASE events CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;

CREATE USER IF NOT EXISTS 'events_svc'@'%' IDENTIFIED BY 'events_dev_pw';
GRANT SELECT, INSERT, UPDATE, DELETE ON events.* TO 'events_svc'@'%';
FLUSH PRIVILEGES;

USE events;

-- 2. Tables
CREATE TABLE venue (
  id        BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
  name      VARCHAR(120) NOT NULL,
  city      VARCHAR(80)  NOT NULL,
  capacity  INT          NOT NULL
);

CREATE TABLE event (
  id              BIGINT       NOT NULL AUTO_INCREMENT PRIMARY KEY,
  venue_id        BIGINT       NOT NULL,
  title           VARCHAR(160) NOT NULL,
  artist          VARCHAR(120) NOT NULL,
  category        VARCHAR(20)  NOT NULL,
  starts_at       DATETIME     NOT NULL,
  price_cents     INT          NOT NULL,
  total_seats     INT          NOT NULL,
  available_seats INT          NOT NULL,
  description     TEXT,
  CONSTRAINT fk_event_venue FOREIGN KEY (venue_id) REFERENCES venue(id),
  CONSTRAINT chk_seats CHECK (available_seats >= 0 AND available_seats <= total_seats),
  INDEX idx_event_starts (starts_at),
  INDEX idx_event_category_starts (category, starts_at)
);

-- 3. Dummy data: venues
INSERT INTO venue (name, city, capacity) VALUES
  ('O2 Arena',            'Prague',     18000),
  ('Lucerna Music Bar',   'Prague',       800),
  ('Mercedes-Benz Arena', 'Berlin',     17000),
  ('Wiener Stadthalle',   'Vienna',     16000),
  ('Olympiahalle',        'Munich',     15500),
  ('Ziggo Dome',          'Amsterdam',  17000),
  ('Accor Arena',         'Paris',      20000),
  ('Royal Albert Hall',   'London',      5200),
  ('WiZink Center',       'Madrid',     15500),
  ('Teatro alla Scala',   'Milan',       2000);

-- 4. Dummy data: 2000 events, generated from a number sequence (1..2000).
--    Same result every time -> every experiment starts with identical data.
SET SESSION cte_max_recursion_depth = 3000;

INSERT INTO event (venue_id, title, artist, category, starts_at,
                   price_cents, total_seats, available_seats, description)
WITH RECURSIVE seq (n) AS (
  SELECT 1
  UNION ALL
  SELECT n + 1 FROM seq WHERE n < 2000
),
gen AS (
  SELECT n,
         1 + MOD(n * 7, 10) AS venue_id,
         CONCAT('The ',
                ELT(1 + MOD(n, 12), 'Electric','Silent','Golden','Midnight','Crimson','Neon',
                                    'Wild','Velvet','Northern','Lucky','Cosmic','Frozen'),
                ' ',
                ELT(1 + MOD(n * 5, 12), 'Wolves','Echoes','Rivers','Hearts','Lights','Machines',
                                        'Ghosts','Tigers','Waves','Kings','Stars','Giants'))
           AS artist,
         ELT(1 + MOD(n * 3, 5), 'CONCERT','THEATRE','SPORTS','COMEDY','FESTIVAL') AS category
  FROM seq
)
SELECT g.venue_id,
       CONCAT(g.artist, ' - ', ELT(1 + MOD(g.n, 5), 'Live', 'World Tour', 'Night', 'Unplugged', 'Special')),
       g.artist,
       g.category,
       TIMESTAMP('2027-01-01 19:00:00') + INTERVAL MOD(g.n * 37, 720) DAY,
       ELT(1 + MOD(g.n * 13, 6), 1900, 2900, 3900, 4900, 6900, 8900),
       FLOOR(v.capacity * (0.5 + MOD(g.n, 50) / 100)),
       FLOOR(v.capacity * (0.5 + MOD(g.n, 50) / 100)),
       CONCAT(g.artist, ' at ', v.name, ', ', v.city, '. Category: ', LOWER(g.category), '.')
FROM gen g
JOIN venue v ON v.id = g.venue_id;

-- 5. Check
SELECT COUNT(*) AS venues FROM venue;
SELECT COUNT(*) AS events FROM event;
SELECT id, title, category, starts_at, available_seats FROM event ORDER BY id LIMIT 5;
