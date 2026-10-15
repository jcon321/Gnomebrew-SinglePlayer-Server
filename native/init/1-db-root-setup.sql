-- One-time MariaDB setup for the native runtime. Needs root:
--   sudo mariadb < native/init/1-db-root-setup.sql
-- Credentials match docker/config/eqemu_config.json and login.json.
-- Unlike the Docker image (peq@'%' on *.*), access is limited to localhost and the peq database.
CREATE DATABASE IF NOT EXISTS peq;
CREATE USER IF NOT EXISTS 'peq'@'localhost' IDENTIFIED BY 'peqpass';
CREATE USER IF NOT EXISTS 'peq'@'127.0.0.1' IDENTIFIED BY 'peqpass';
GRANT ALL PRIVILEGES ON peq.* TO 'peq'@'localhost';
GRANT ALL PRIVILEGES ON peq.* TO 'peq'@'127.0.0.1';
