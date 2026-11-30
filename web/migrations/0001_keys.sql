-- Friend Pro keys. Only hashes are stored; the keys themselves exist only on
-- the list Milan prints with scripts/make-keys.ts.
CREATE TABLE keys (
  key_hash    TEXT PRIMARY KEY,
  key_id      TEXT NOT NULL,           -- public id, first 10 hex chars of the hash
  label       TEXT NOT NULL DEFAULT '',-- who it was handed to
  max_devices INTEGER NOT NULL DEFAULT 2,
  created_at  INTEGER NOT NULL,
  revoked_at  INTEGER
);
CREATE TABLE redemptions (
  key_hash    TEXT NOT NULL REFERENCES keys(key_hash),
  device_id   TEXT NOT NULL,
  redeemed_at INTEGER NOT NULL,
  PRIMARY KEY (key_hash, device_id)
);
-- Per-caller attempt counter, one row per caller per hour.
CREATE TABLE attempts (
  bucket TEXT PRIMARY KEY,
  n      INTEGER NOT NULL
);
