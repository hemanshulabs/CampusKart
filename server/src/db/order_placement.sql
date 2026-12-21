-- Run after schema.sql. One call is one database transaction.
CREATE OR REPLACE FUNCTION campus_place_order(
  p_clerk_user_id TEXT,
  p_idempotency_key TEXT,
  p_order_id TEXT,
  p_order_reference TEXT,
  p_event_id TEXT,
  p_pickup_location TEXT,
  p_pickup_window TEXT,
  p_pickup_date DATE
)
RETURNS TABLE (
  id TEXT,
  order_reference TEXT,
  status TEXT,
  pickup_location TEXT,
  pickup_window TEXT,
  pickup_date TEXT,
  total_minor INTEGER,
  created_at TIMESTAMPTZ
)
LANGUAGE plpgsql
AS $campus_order$
DECLARE
  v_item RECORD;
  v_product RECORD;
  v_total BIGINT := 0;
  v_count INTEGER := 0;
BEGIN
  -- Serialize repeated submissions by one account, including the same key.
  PERFORM 1 FROM campus_accounts a
  WHERE a.clerk_user_id = p_clerk_user_id AND a.role = 'staff' AND a.status = 'active'
  FOR UPDATE;
  IF NOT FOUND THEN
    RETURN;
  END IF;

  RETURN QUERY
    SELECT o.id, o.order_reference, o.status, o.pickup_location,
           o.pickup_window, o.pickup_date::text, o.total_minor, o.created_at
    FROM orders o
    WHERE o.clerk_user_id = p_clerk_user_id
      AND o.idempotency_key = p_idempotency_key;
  IF FOUND THEN
    RETURN;
  END IF;

  -- Lock in a fixed order to prevent conflicting baskets from deadlocking.
  FOR v_item IN
    SELECT ci.product_id, ci.quantity
    FROM cart_items ci
    WHERE ci.clerk_user_id = p_clerk_user_id
    ORDER BY ci.product_id
    FOR UPDATE
  LOOP
    SELECT p.id, p.name, p.supplier_id, p.price_minor, p.unit,
           p.stock_quantity, p.status, p.is_available
    INTO v_product
    FROM catalog_products p
    WHERE p.id = v_item.product_id
    FOR UPDATE;

    IF NOT FOUND OR v_product.status <> 'published'
       OR NOT v_product.is_available
       OR v_product.stock_quantity < v_item.quantity THEN
      RETURN;
    END IF;
    v_count := v_count + 1;
    v_total := v_total + v_product.price_minor::BIGINT * v_item.quantity;
  END LOOP;

  IF v_count = 0 OR v_total > 2147483647 THEN
    RETURN;
  END IF;

  INSERT INTO orders (id, order_reference, clerk_user_id, status,
                      pickup_location, pickup_window, pickup_date, total_minor, idempotency_key)
  VALUES (p_order_id, p_order_reference, p_clerk_user_id, 'placed',
          p_pickup_location, p_pickup_window, p_pickup_date, v_total::INTEGER, p_idempotency_key);

  -- Product locks remain held while stock and order snapshots are written.
  INSERT INTO order_items (order_id, product_id, product_name, supplier_id,
                           unit_price_minor, unit, quantity)
  SELECT p_order_id, p.id, p.name, p.supplier_id, p.price_minor, p.unit, ci.quantity
  FROM cart_items ci
  JOIN catalog_products p ON p.id = ci.product_id
  WHERE ci.clerk_user_id = p_clerk_user_id;

  INSERT INTO order_fulfillments(order_id,supplier_id,status,subtotal_minor)
  SELECT i.order_id,i.supplier_id,'placed',sum(i.quantity*i.unit_price_minor)
    FROM order_items i WHERE i.order_id=p_order_id GROUP BY i.order_id,i.supplier_id;

  UPDATE catalog_products p
  SET stock_quantity = p.stock_quantity - ci.quantity, updated_at = NOW()
  FROM cart_items ci
  WHERE ci.clerk_user_id = p_clerk_user_id AND ci.product_id = p.id;

  INSERT INTO order_status_events
    (id, order_id, from_status, to_status, actor_clerk_user_id, reason)
  VALUES (p_event_id, p_order_id, NULL, 'placed', p_clerk_user_id,
          'Order placed by staff');

  INSERT INTO payment_records (order_id, method, status)
  VALUES (p_order_id, 'pay_at_pickup', 'pending');

  DELETE FROM cart_items WHERE clerk_user_id = p_clerk_user_id;

  RETURN QUERY
    SELECT o.id, o.order_reference, o.status, o.pickup_location,
           o.pickup_window, o.pickup_date::text, o.total_minor, o.created_at
    FROM orders o WHERE o.id = p_order_id;
END;
$campus_order$;
