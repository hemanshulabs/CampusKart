-- The parent row serializes pickup, supplier decisions and staff cancellation.
CREATE OR REPLACE FUNCTION campus_fulfill(
  p_order TEXT, p_actor TEXT, p_supplier TEXT, p_next TEXT, p_reason TEXT,
  p_collected BOOLEAN, p_event TEXT
) RETURNS TEXT LANGUAGE plpgsql AS $fulfill$
DECLARE
  a campus_accounts%ROWTYPE;
  o orders%ROWTYPE;
  pay payment_records%ROWTYPE;
  part order_fulfillments%ROWTYPE;
  target TEXT;
  from_state TEXT;
  summary TEXT;
  label TEXT;
  remaining INTEGER;
  due INTEGER;
  cash INTEGER;
BEGIN
  SELECT * INTO a FROM campus_accounts WHERE clerk_user_id=p_actor AND status='active' FOR SHARE;
  IF NOT FOUND THEN RETURN 'forbidden'; END IF;
  SELECT * INTO o FROM orders WHERE id=p_order FOR UPDATE;
  IF NOT FOUND THEN RETURN 'missing'; END IF;
  SELECT * INTO pay FROM payment_records WHERE order_id=p_order FOR UPDATE;
  IF NOT FOUND THEN RETURN 'payment'; END IF;

  IF a.role='staff' THEN
    IF o.clerk_user_id<>p_actor OR p_next<>'cancelled' THEN RETURN 'forbidden'; END IF;
    IF o.status<>'placed' OR EXISTS (SELECT 1 FROM order_fulfillments WHERE order_id=p_order AND status NOT IN ('placed','rejected','cancelled')) THEN RETURN 'conflict'; END IF;
    from_state := 'placed';
    label := 'Order';
  ELSE
    IF a.role='supplier' THEN
      target := a.supplier_id;
      IF target IS NULL OR (p_supplier IS NOT NULL AND p_supplier<>target) OR p_next='cancelled'
        OR NOT EXISTS (SELECT 1 FROM supplier_organizations WHERE id=target AND status='active')
        THEN RETURN 'forbidden'; END IF;
    ELSIF a.role='administrator' AND length(coalesce(trim(p_reason),''))>=3 THEN
      target := p_supplier;
      IF target IS NULL THEN
        SELECT min(supplier_id) INTO target FROM order_fulfillments WHERE order_id=p_order HAVING count(*)=1;
      END IF;
    ELSE RETURN 'forbidden';
    END IF;
    SELECT * INTO part FROM order_fulfillments WHERE order_id=p_order AND supplier_id=target FOR UPDATE;
    IF NOT FOUND THEN RETURN 'missing'; END IF;
    from_state := part.status;
    SELECT name INTO label FROM supplier_organizations WHERE id=target;
    label := coalesce(label,'Supplier');
    IF NOT ((from_state='placed' AND p_next IN ('accepted','rejected'))
      OR (from_state='accepted' AND p_next='preparing')
      OR (from_state='preparing' AND p_next='ready')
      OR (from_state='ready' AND p_next='completed')
      OR (from_state IN ('placed','accepted','preparing','ready') AND p_next='cancelled' AND a.role='administrator'))
      THEN RETURN 'conflict'; END IF;
  END IF;
  IF p_next='rejected' AND length(coalesce(trim(p_reason),''))<3 THEN RETURN 'reason'; END IF;
  IF p_next IN ('cancelled','rejected') THEN
    -- Never silently reduce an amount already collected or claimed online.
    IF (pay.method='razorpay' OR pay.status='paid') AND
       (p_next='rejected' OR (target IS NOT NULL AND EXISTS (
          SELECT 1 FROM order_fulfillments WHERE order_id=p_order AND supplier_id<>target AND status NOT IN ('cancelled','rejected'))))
       THEN RETURN 'payment'; END IF;
    PERFORM 1 FROM catalog_products p JOIN order_items i ON i.product_id=p.id
      JOIN order_fulfillments f ON f.order_id=i.order_id AND f.supplier_id=i.supplier_id
      WHERE i.order_id=p_order AND (target IS NULL OR i.supplier_id=target)
        AND f.status NOT IN ('rejected','cancelled') ORDER BY p.id FOR UPDATE OF p;
    UPDATE catalog_products p SET stock_quantity=p.stock_quantity+i.quantity,updated_at=now()
      FROM order_items i JOIN order_fulfillments f USING(order_id,supplier_id)
      WHERE i.order_id=p_order AND i.product_id=p.id AND (target IS NULL OR i.supplier_id=target)
        AND f.status NOT IN ('rejected','cancelled');
  ELSIF pay.method='razorpay' AND pay.status<>'paid' THEN RETURN 'payment';
  ELSIF p_next='completed' AND pay.method='pay_at_pickup' AND pay.status<>'paid' THEN
    IF NOT coalesce(p_collected,false) OR pay.status='refunded' THEN RETURN 'payment'; END IF;
    cash := part.subtotal_minor;
  END IF;

  UPDATE order_fulfillments SET status=p_next, reason=p_reason, updated_at=now(),
    actor_id=p_actor, collected_minor=coalesce(cash,collected_minor)
    WHERE order_id=p_order AND (target IS NULL OR supplier_id=target)
      AND status NOT IN ('cancelled','rejected','completed');
  IF NOT FOUND THEN RETURN 'conflict'; END IF;

  SELECT count(*) FILTER(WHERE status NOT IN ('cancelled','rejected')),
    coalesce(sum(subtotal_minor) FILTER(WHERE status NOT IN ('cancelled','rejected')),0),
    CASE WHEN bool_or(status='placed') THEN 'placed'
      WHEN bool_or(status='accepted') THEN 'accepted'
      WHEN bool_or(status='preparing') THEN 'preparing'
      WHEN bool_or(status='ready') THEN 'ready'
      WHEN bool_or(status='completed') THEN 'completed'
      WHEN bool_and(status='rejected') THEN 'rejected' ELSE 'cancelled' END
    INTO remaining,due,summary FROM order_fulfillments WHERE order_id=p_order;
  UPDATE orders SET status=summary, updated_at=now(),
    total_minor=CASE WHEN remaining=0 AND (pay.status='paid' OR pay.method='razorpay') THEN o.total_minor ELSE due END
    WHERE id=p_order;
  IF summary='completed' AND pay.method='pay_at_pickup' AND pay.status<>'paid' THEN
    UPDATE payment_records SET status='paid',updated_at=now(),updated_by_clerk_user_id=p_actor WHERE order_id=p_order;
  END IF;
  INSERT INTO order_status_events(id,order_id,from_status,to_status,actor_clerk_user_id,reason,supplier_id)
    VALUES(p_event,p_order,from_state,p_next,p_actor,p_reason,target);
  INSERT INTO order_notifications(id,clerk_user_id,order_id,title,body)
    VALUES(p_event,o.clerk_user_id,p_order,label||' - '||p_next,
      o.order_reference||' - '||label||' - '||p_next||CASE WHEN p_next IN ('rejected','cancelled') THEN coalesce(': '||p_reason,'') ELSE '' END);
  IF cash IS NOT NULL THEN
    INSERT INTO access_audit_events(id,actor_clerk_user_id,entity_type,entity_id,action,reason,changed_fields)
      VALUES(p_event,p_actor,'payment_record',p_order,'pickup_collected','Supplier portion collected at pickup',
        jsonb_build_object('supplierId',target,'amountMinor',cash));
  END IF;
  RETURN 'ok';
END;
$fulfill$;
