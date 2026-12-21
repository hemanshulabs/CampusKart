import { Hono } from 'hono';
import { healthRoutes } from './modules/health/health.routes.js';
import { profileRoutes } from './modules/auth/profile.routes.js';
import { registrationRoutes } from './modules/auth/registration.routes.js';
import { catalogRoutes } from './modules/catalog/catalog.routes.js';
import { cartRoutes } from './modules/cart/cart.routes.js';
import { orderRoutes } from './modules/orders/order.routes.js';
import { productRoutes } from './modules/supplier/product.routes.js';
import { catalogAdminRoutes } from './modules/admin/catalog.routes.js';
import { notificationRoutes } from './modules/notifications/notification.routes.js';
import { accountAdminRoutes } from './modules/admin/account.routes.js';
import { supplierAdminRoutes } from './modules/admin/supplier.routes.js';
import { paymentAdminRoutes } from './modules/admin/payment.routes.js';
import { auditAdminRoutes } from './modules/admin/audit.routes.js';
import { supportRoutes, supportAdminRoutes } from './modules/support/support.routes.js';
import type { AppEnv } from './types.js';
import { paymentRoutes, paymentWebhookRoutes } from './modules/payments/payment.routes.js';

export const app = new Hono<AppEnv>().basePath('/api/v1');

app.get('/', (context) =>
  context.json({ name: 'CampusKart API', version: 'v1' }),
);
app.route('/health', healthRoutes);
app.route('/me', profileRoutes);
app.route('/registration', registrationRoutes);
app.route('/catalog', catalogRoutes);
app.route('/cart', cartRoutes);
app.route('/orders', orderRoutes);
app.route('/payments', paymentRoutes);
app.route('/webhooks/razorpay', paymentWebhookRoutes);
app.route('/supplier/products', productRoutes);
app.route('/admin/catalog', catalogAdminRoutes);
app.route('/notifications', notificationRoutes);
app.route('/admin/accounts', accountAdminRoutes);
app.route('/admin/suppliers', supplierAdminRoutes);
app.route('/admin/payments', paymentAdminRoutes);
app.route('/admin/audit', auditAdminRoutes);
app.route('/support', supportRoutes);
app.route('/admin/support', supportAdminRoutes);

app.notFound((context) => context.json({ error: 'Not found' }, 404));
app.onError((error, context) => {
  console.error('Unhandled API error', error);
  return context.json({ error: 'Internal server error' }, 500);
});
