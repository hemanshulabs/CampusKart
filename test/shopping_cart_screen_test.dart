import 'dart:io';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/cart/campus_cart.dart';
import 'package:campus_kart/features/cart/data/staff_cart_repository.dart';
import 'package:campus_kart/features/cart/shopping_cart_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _CartRepository extends StaffCartRepository {
  _CartRepository({this.failure});

  final Object? failure;

  @override
  Future<CampusCart> get(String sessionToken) async {
    if (failure != null) throw failure!;
    return const CampusCart(items: [], subtotalMinor: 0);
  }
}

Widget _screen(StaffCartRepository repository) {
  return MaterialApp(
    home: ShoppingCartScreen(
      repository: repository,
      sessionToken: () async => 'staff-token',
    ),
  );
}

void main() {
  testWidgets('shopping cart renders the empty basket state', (tester) async {
    await tester.pumpWidget(_screen(_CartRepository()));
    await tester.pumpAndSettle();

    expect(find.text('Your basket is empty'), findsOneWidget);
    expect(find.text('Start shopping'), findsOneWidget);
  });

  testWidgets('shopping cart explains offline access and offers retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      _screen(_CartRepository(failure: const SocketException('offline'))),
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

  testWidgets('shopping cart explains service failures', (tester) async {
    await tester.pumpWidget(
      _screen(
        _CartRepository(
          failure: const CampusApiException('service down', statusCode: 503),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Your basket is temporarily unavailable. Retry when the service is ready.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shopping cart explains an expired session', (tester) async {
    await tester.pumpWidget(
      _screen(
        _CartRepository(
          failure: const CampusApiException('expired', statusCode: 401),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Your session has expired. Sign in again to view your basket.'),
      findsOneWidget,
    );
  });
}
