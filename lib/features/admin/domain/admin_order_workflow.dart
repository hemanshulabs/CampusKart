/// The admin UI's forward fulfillment action. The API remains the authority
/// for role, current state, and any required audit reason.
String? nextAdminOrderStatus(String status) => switch (status) {
  'placed' => 'accepted',
  'accepted' => 'preparing',
  'preparing' => 'ready',
  'ready' => 'completed',
  _ => null,
};
