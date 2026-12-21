import 'package:campus_kart/core/orders/campus_order.dart';
import 'package:campus_kart/features/orders/order_confirmation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

CampusOrder order({String? date}) => CampusOrder.fromJson({
  'id': '1',
  'orderReference': 'CK-001',
  'status': 'placed',
  'pickupLocation': 'Campus collection counter',
  'pickupWindow': '13:00 - 13:30',
  'pickupDate': date,
  'createdAt': '2026-12-18T12:00:00Z',
  'totalMinor': 100,
});

void main() {
  test('legacy orders keep their original window without an invented date', () {
    expect(order().pickupSchedule, '13:00 - 13:30');
  });
  testWidgets(
    'dated confirmation keeps payment and tracking accessible on short phones',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: OrderConfirmationScreen(order: order(date: '2026-12-21')),
        ),
      );
      expect(find.text('Pickup: 21/12/2026 • 13:00 - 13:30'), findsOneWidget);
      await tester.ensureVisible(find.text('Payment options'));
      await tester.pumpAndSettle();
      expect(find.text('Payment options').hitTestable(), findsOneWidget);
      expect(find.text('Track Order').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
