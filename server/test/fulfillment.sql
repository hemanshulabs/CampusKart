-- Run in an isolated database after migrations. Fixtures roll back.
BEGIN;
INSERT INTO supplier_organizations(id,name,status) VALUES ('x','Store X','active'),('y','Store Y','active');
INSERT INTO campus_accounts(clerk_user_id,role,status,supplier_id) VALUES
 ('buyer','staff','active',null),('x','supplier','active','x'),('y','supplier','active','y'),('admin','administrator','active',null);
INSERT INTO catalog_categories(id,name) VALUES ('sample','Test');
INSERT INTO catalog_products(id,name,category_id,supplier_id,price_minor,unit,stock_quantity,status,is_available)
 VALUES ('x','Notebook','sample','x',3500,'each',10,'published',true),('y','Pen','sample','y',500,'each',10,'published',true);
DO $test$
DECLARE n INTEGER; k TEXT;
BEGIN
 FOR n IN 1..4 LOOP
  k := 'test-'||n;
  INSERT INTO cart_items(clerk_user_id,product_id,quantity) VALUES ('buyer','x',1),('buyer','y',2);
  PERFORM campus_place_order('buyer',k,k,k,k,'canteen','1pm',current_date);
  ASSERT (SELECT count(*) FROM campus_order_progress WHERE order_id=k)=2;
  ASSERT campus_fulfill(k,'x','y','accepted',null,false,k||'wrong')='forbidden';
  ASSERT campus_fulfill(k,'x',null,'ready',null,false,k||'skip')='conflict';
  ASSERT campus_fulfill(k,'x',null,'rejected','',false,k||'empty')='reason';
  IF n=1 THEN
    ASSERT campus_fulfill(k,'buyer',null,'cancelled',null,false,'cancel')='ok';
    ASSERT (SELECT min(stock_quantity) FROM catalog_products WHERE id IN ('x','y'))=10;
    CONTINUE;
  END IF;
  IF n=4 THEN
    ASSERT campus_fulfill(k,'x',null,'accepted',null,false,'first')='ok';
    ASSERT campus_fulfill(k,'buyer',null,'cancelled',null,false,'late')='conflict';
    ASSERT campus_fulfill(k,'x',null,'preparing',null,false,'cook')='ok';
    ASSERT campus_fulfill(k,'x',null,'ready',null,false,'ready')='ok';
    ASSERT campus_fulfill(k,'x',null,'completed',null,true,'done')='ok';
    ASSERT (SELECT status='pending' FROM payment_records WHERE order_id=k);
    ASSERT (SELECT status='placed' FROM orders WHERE id=k);
    ASSERT campus_fulfill(k,'admin','y','accepted','',false,'override')='forbidden';
    ASSERT campus_fulfill(k,'admin','y','accepted','Approved by phone',false,'override')='ok';
    ASSERT campus_fulfill(k,'y',null,'preparing',null,false,'cook2')='ok';
    ASSERT campus_fulfill(k,'y',null,'ready',null,false,'ready2')='ok';
    ASSERT campus_fulfill(k,'y',null,'completed',null,true,'done2')='ok';
    ASSERT (SELECT status='paid' FROM payment_records WHERE order_id=k);
    ASSERT (SELECT sum(collected_minor) FROM order_fulfillments WHERE order_id=k)=4500;
    ASSERT (SELECT status='completed' AND total_minor=4500 FROM orders WHERE id=k);
    CONTINUE;
  END IF;
  ASSERT campus_fulfill(k,'y',null,'rejected','Out of stock',false,k||'r')='ok';
  ASSERT campus_fulfill(k,'y',null,'rejected','Out of stock',false,k||'r2')='conflict';
  ASSERT (SELECT stock_quantity FROM catalog_products WHERE id='y')=10;
  ASSERT (SELECT total_minor FROM orders WHERE id=k)=3500;
  IF n=2 THEN
    ASSERT campus_fulfill(k,'x',null,'rejected','Unavailable',false,'all')='ok';
    ASSERT (SELECT status='rejected' AND total_minor=0 FROM orders WHERE id=k);
    CONTINUE;
  END IF;
  ASSERT campus_fulfill(k,'x',null,'accepted',null,false,k||'a')='ok';
  ASSERT campus_fulfill(k,'buyer',null,'cancelled',null,false,k||'late')='conflict';
  ASSERT campus_fulfill(k,'x',null,'preparing',null,false,k||'p')='ok';
  ASSERT campus_fulfill(k,'x',null,'ready',null,false,k||'b')='ok';
  ASSERT campus_fulfill(k,'x',null,'completed',null,false,k||'early')='payment';
  ASSERT campus_fulfill(k,'x',null,'completed',null,true,k||'c')='ok';
  ASSERT (SELECT status='paid' FROM payment_records WHERE order_id=k);
  ASSERT (SELECT count(*) FROM order_notifications WHERE order_id=k)=5;
 END LOOP;
END;
$test$;
ROLLBACK;
