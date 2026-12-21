ALTER TABLE payment_records DROP CONSTRAINT IF EXISTS payment_records_method_check;
ALTER TABLE payment_records ADD CONSTRAINT payment_records_method_check CHECK (method IN ('pay_at_pickup', 'razorpay'));
ALTER TABLE payment_records ADD COLUMN IF NOT EXISTS provider_order_id TEXT;
ALTER TABLE payment_records ADD COLUMN IF NOT EXISTS provider_payment_id TEXT;
ALTER TABLE payment_records ADD COLUMN IF NOT EXISTS initiation_token TEXT;
ALTER TABLE payment_records ADD COLUMN IF NOT EXISTS initiation_started_at TIMESTAMPTZ;
CREATE UNIQUE INDEX IF NOT EXISTS payment_provider_order_idx ON payment_records(provider_order_id) WHERE provider_order_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS payment_provider_payment_idx ON payment_records(provider_payment_id) WHERE provider_payment_id IS NOT NULL;
CREATE TABLE IF NOT EXISTS provider_payment_events (
  payment_id TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('paid', 'refunded')),
  order_id TEXT NOT NULL REFERENCES orders(id),
  verified_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY(payment_id, status)
);

CREATE TABLE IF NOT EXISTS push_devices (
  token TEXT PRIMARY KEY,
  clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id) ON DELETE CASCADE,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS push_devices_owner_idx ON push_devices(clerk_user_id);
