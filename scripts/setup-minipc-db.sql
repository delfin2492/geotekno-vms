-- Jalankan skrip ini di PostgreSQL Windows (psql -U postgres -f scripts/setup-minipc-db.sql)
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_catalog.pg_roles WHERE rolname = 'nav_user') THEN
    CREATE ROLE nav_user WITH LOGIN PASSWORD 'nav_password123';
  END IF;
END
$$;

SELECT 'CREATE DATABASE navigation_db OWNER nav_user'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'navigation_db')\gexec

\c navigation_db
CREATE EXTENSION IF NOT EXISTS postgis;
GRANT ALL PRIVILEGES ON DATABASE navigation_db TO nav_user;
GRANT ALL ON SCHEMA public TO nav_user;

