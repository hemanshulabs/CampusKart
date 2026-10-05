import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/cart/campus_cart.dart';
import 'package:campus_kart/features/cart/checkout_screen.dart';
import 'package:campus_kart/features/cart/data/staff_cart_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _CheckoutRepository extends StaffCartRepository {
  _CheckoutRepository({this.failure});

  final Object? failure;

  @override
  Future<CampusCart> get(String sessionToken) async {
    if (failure != null) throw failure!;
    return const CampusCart(items: [], subtotalMinor: 0);
  }
}

Widget _screen(StaffCartRepository repository) {
  return MaterialApp(
    home: CheckoutScreen(
      repository: repository,
      sessionToken: () async => 'staff-token',
    ),
  );
}

void main() {
  testWidgets('checkout explains an empty basket', (tester) async {
    await tester.pumpWidget(_screen(_CheckoutRepository()));
    await tester.pumpAndSettle();

    expect(find.text('Your basket is empty.'), findsOneWidget);
  });

  testWidgets('checkout explains offline access and offers retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_CheckoutRepository(failure: const SocketException('offline'))),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'You appear to be offline. Reconnect to campus Wi-Fi or the approved VPN, then retry.',
      ),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('checkout explains service failures', (tester) async {
    await tester.pumpWidget(
      _screen(
        _CheckoutRepository(
          failure: const CampusApiException('service down', statusCode: 503),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Checkout is temporarily unavailable. Retry when the service is ready.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('checkout explains an expired session', (tester) async {
    await tester.pumpWidget(
      _screen(
        _CheckoutRepository(
          failure: const CampusApiException('expired', statusCode: 401),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Your session has expired. Sign in again to review your order.',
      ),
      findsOneWidget,
    );
  });
}
