CREATE OR REPLACE FUNCTION campus_claim_online_payment(p_order_id TEXT, p_user_id TEXT, p_token TEXT)
RETURNS TABLE(order_id TEXT)
LANGUAGE plpgsql AS $payment_claim$
DECLARE v_status TEXT;
BEGIN
  -- Serialize payment-method selection with fulfillment. Each subsequent
  -- statement reads a fresh snapshot after the order row lock is acquired.
  SELECT o.status INTO v_status FROM orders o
    WHERE o.id = p_order_id AND o.clerk_user_id = p_user_id FOR UPDATE;
  IF v_status IS DISTINCT FROM 'placed' OR EXISTS (
    SELECT 1 FROM order_fulfillments f WHERE f.order_id=p_order_id AND status <> 'placed'
  ) THEN RETURN; END IF;
  RETURN QUERY
    INSERT INTO payment_records AS p (order_id, method, initiation_token, initiation_started_at)
    VALUES (p_order_id, 'razorpay', p_token, NOW())
    ON CONFLICT ON CONSTRAINT payment_records_pkey DO UPDATE
      SET method = 'razorpay', initiation_token = p_token, initiation_started_at = NOW(), updated_at = NOW()
      WHERE p.status IN ('pending', 'failed') AND p.provider_order_id IS NULL
        AND (p.initiation_started_at IS NULL OR p.initiation_started_at < NOW() - INTERVAL '1 minute')
    RETURNING p.order_id;
END;
$payment_claim$;
