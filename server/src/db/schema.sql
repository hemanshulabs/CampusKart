-- CampusKart account authorization is owned by the server, not Clerk claims.
-- Apply this migration to the configured Neon database before enabling access.

CREATE TABLE IF NOT EXISTS campus_accounts (
  clerk_user_id TEXT PRIMARY KEY,
  role TEXT NOT NULL CHECK (role IN ('staff', 'supplier', 'administrator')),
  status TEXT NOT NULL CHECK (status IN ('pending', 'active', 'suspended', 'deactivated')),
  display_name TEXT,
  contact_email TEXT,
  supplier_id TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE campus_accounts ADD COLUMN IF NOT EXISTS contact_email TEXT;

CREATE INDEX IF NOT EXISTS campus_accounts_status_idx
  ON campus_accounts (status);

CREATE TABLE IF NOT EXISTS supplier_organizations (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  contact_name TEXT,
  contact_email TEXT,
  status TEXT NOT NULL CHECK (status IN ('pending', 'active', 'suspended')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS supplier_organizations_status_idx
  ON supplier_organizations (status, name);

-- Preserve existing configured supplier IDs when this schema is introduced.
INSERT INTO supplier_organizations (id, name, status)
SELECT DISTINCT supplier_id, supplier_id, 'active'
FROM campus_accounts
WHERE supplier_id IS NOT NULL
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS access_audit_events (
  id TEXT PRIMARY KEY,
  actor_clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
  entity_type TEXT NOT NULL,
  entity_id TEXT NOT NULL,
  action TEXT NOT NULL,
  reason TEXT NOT NULL,
  changed_fields JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS access_audit_events_entity_idx
  ON access_audit_events (entity_type, entity_id, created_at DESC);

CREATE INDEX IF NOT EXISTS access_audit_events_created_at_idx
  ON access_audit_events (created_at DESC);

CREATE TABLE IF NOT EXISTS catalog_categories (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS catalog_products (
  id TEXT PRIMARY KEY,
  category_id TEXT NOT NULL REFERENCES catalog_categories(id),
  supplier_id TEXT NOT NULL,
  name TEXT NOT NULL,
  description TEXT,
  price_minor INTEGER NOT NULL CHECK (price_minor >= 0),
  unit TEXT NOT NULL,
  stock_quantity INTEGER NOT NULL CHECK (stock_quantity >= 0),
  image_url TEXT,
  status TEXT NOT NULL CHECK (status IN ('draft', 'pending_review', 'published', 'paused')),
  is_available BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS catalog_products_listing_idx
  ON catalog_products (status, is_available, category_id, name);

CREATE TABLE IF NOT EXISTS catalog_change_events (
  id TEXT PRIMARY KEY,
  product_id TEXT NOT NULL REFERENCES catalog_products(id) ON DELETE CASCADE,
  actor_clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
  action TEXT NOT NULL CHECK (action IN ('created', 'updated', 'approved', 'rejected', 'paused', 'resumed')),
  changed_fields JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS catalog_change_events_product_idx
  ON catalog_change_events (product_id, created_at DESC);

CREATE INDEX IF NOT EXISTS catalog_change_events_created_at_idx
  ON catalog_change_events (created_at DESC);

CREATE TABLE IF NOT EXISTS cart_items (
  clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
  product_id TEXT NOT NULL REFERENCES catalog_products(id),
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (clerk_user_id, product_id)
);

CREATE INDEX IF NOT EXISTS cart_items_user_idx
  ON cart_items (clerk_user_id, updated_at);

CREATE TABLE IF NOT EXISTS orders (
  id TEXT PRIMARY KEY,
  order_reference TEXT NOT NULL UNIQUE,
  clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
  status TEXT NOT NULL CHECK (status IN ('placed', 'accepted', 'preparing', 'ready', 'completed', 'cancelled')),
  pickup_location TEXT NOT NULL,
  pickup_window TEXT NOT NULL,
  total_minor INTEGER NOT NULL CHECK (total_minor >= 0),
  idempotency_key TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (clerk_user_id, idempotency_key)
);

CREATE INDEX IF NOT EXISTS orders_user_idx
  ON orders (clerk_user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS payment_records (
  order_id TEXT PRIMARY KEY REFERENCES orders(id) ON DELETE CASCADE,
  method TEXT NOT NULL DEFAULT 'pay_at_pickup' CHECK (method = 'pay_at_pickup'),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'paid', 'refunded', 'failed')),
  reference TEXT,
  updated_by_clerk_user_id TEXT REFERENCES campus_accounts(clerk_user_id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS payment_records_status_idx
  ON payment_records (status, updated_at DESC);

CREATE TABLE IF NOT EXISTS order_items (
  order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id TEXT NOT NULL REFERENCES catalog_products(id),
  product_name TEXT NOT NULL,
  supplier_id TEXT NOT NULL,
  unit_price_minor INTEGER NOT NULL CHECK (unit_price_minor >= 0),
  unit TEXT NOT NULL,
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  PRIMARY KEY (order_id, product_id)
);

CREATE TABLE IF NOT EXISTS order_status_events (
  id TEXT PRIMARY KEY,
  order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  from_status TEXT,
  to_status TEXT NOT NULL CHECK (to_status IN ('placed', 'accepted', 'preparing', 'ready', 'completed', 'cancelled')),
  actor_clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
  reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS order_status_events_order_idx
  ON order_status_events (order_id, created_at);

CREATE INDEX IF NOT EXISTS order_status_events_created_at_idx
  ON order_status_events (created_at DESC);

CREATE TABLE IF NOT EXISTS order_notifications (
  id TEXT PRIMARY KEY,
  clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
  order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS order_notifications_user_idx
  ON order_notifications (clerk_user_id, created_at DESC);

CREATE TABLE IF NOT EXISTS support_requests (
  id TEXT PRIMARY KEY,
  reference TEXT NOT NULL UNIQUE,
  clerk_user_id TEXT NOT NULL REFERENCES campus_accounts(clerk_user_id),
  order_id TEXT NOT NULL REFERENCES orders(id),
  issue_type TEXT NOT NULL CHECK (issue_type IN ('missing_item', 'wrong_item', 'quality_issue', 'other')),
  message TEXT NOT NULL CHECK (char_length(message) BETWEEN 10 AND 1000),
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'resolved')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS support_requests_user_idx
  ON support_requests (clerk_user_id, created_at DESC);

CREATE INDEX IF NOT EXISTS support_requests_status_idx
  ON support_requests (status, created_at DESC);

-- Historical orders have no reliable scheduled date. Leave those values unknown.
ALTER TABLE orders ADD COLUMN IF NOT EXISTS pickup_date DATE;
ALTER TABLE support_requests ADD COLUMN IF NOT EXISTS resolution TEXT
  CHECK (char_length(resolution) BETWEEN 5 AND 1000);
ALTER TABLE support_requests ADD COLUMN IF NOT EXISTS resolved_at TIMESTAMPTZ;

ALTER TABLE orders DROP CONSTRAINT IF EXISTS orders_status_check;
ALTER TABLE orders ADD CONSTRAINT orders_status_check CHECK (status IN ('placed','accepted','preparing','ready','completed','cancelled','rejected'));
ALTER TABLE order_status_events DROP CONSTRAINT IF EXISTS order_status_events_to_status_check;
ALTER TABLE order_status_events ADD CONSTRAINT order_status_events_to_status_check CHECK (to_status IN ('placed','accepted','preparing','ready','completed','cancelled','rejected'));
ALTER TABLE order_status_events ADD COLUMN IF NOT EXISTS supplier_id TEXT;

CREATE TABLE IF NOT EXISTS order_fulfillments (
  order_id TEXT NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  supplier_id TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('placed','accepted','preparing','ready','completed','cancelled','rejected')),
  subtotal_minor INTEGER NOT NULL CHECK (subtotal_minor >= 0),
  collected_minor INTEGER NOT NULL DEFAULT 0 CHECK (collected_minor BETWEEN 0 AND subtotal_minor),
  actor_id TEXT REFERENCES campus_accounts(clerk_user_id),
  reason TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY(order_id,supplier_id)
);
CREATE INDEX IF NOT EXISTS supplier_fulfillment_idx ON order_fulfillments(supplier_id,updated_at DESC);
INSERT INTO order_fulfillments(order_id,supplier_id,status,subtotal_minor,updated_at)
  SELECT o.id,i.supplier_id,o.status,sum(i.quantity*i.unit_price_minor),o.updated_at
  FROM orders o JOIN order_items i ON i.order_id=o.id
  GROUP BY o.id,i.supplier_id ON CONFLICT DO NOTHING;

CREATE OR REPLACE VIEW campus_order_progress AS
SELECT f.order_id, f.supplier_id, f.status, f.subtotal_minor, f.updated_at,
  jsonb_build_object('supplierId',f.supplier_id,'name',coalesce(s.name,'Supplier'),
    'status',f.status,'subtotalMinor',f.subtotal_minor,'collectedMinor',f.collected_minor,
    'updatedAt',f.updated_at,'actorRole',a.role,
    'reason',CASE WHEN f.status IN ('rejected','cancelled') THEN f.reason END,
    'items',(SELECT string_agg(i.product_name||' x '||i.quantity||' (Rs '||round(i.unit_price_minor::numeric*i.quantity/100,2)||')',', ' ORDER BY i.product_name)
      FROM order_items i WHERE i.order_id=f.order_id AND i.supplier_id=f.supplier_id)) AS detail
FROM order_fulfillments f LEFT JOIN supplier_organizations s ON s.id=f.supplier_id
LEFT JOIN campus_accounts a ON a.clerk_user_id=f.actor_id;
