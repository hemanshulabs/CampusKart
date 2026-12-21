import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_kart/main.dart';
import 'package:campus_kart/core/auth/campus_account.dart';
import 'package:campus_kart/core/auth/clerk_context.dart';
import 'package:campus_kart/features/auth/access_restricted_screen.dart';
import 'package:campus_kart/features/auth/admin_sign_in_screen.dart';
import 'package:campus_kart/features/auth/authenticated_session_gate.dart';
import 'package:campus_kart/features/auth/sign_in_screen.dart';
import 'package:campus_kart/features/auth/supplier_access_screen.dart';
import 'package:campus_kart/features/auth/session_expired_screen.dart';
import 'package:campus_kart/features/admin/admin_order_oversight_screen.dart';
import 'package:campus_kart/features/home/home_screen.dart';
import 'package:campus_kart/features/supplier/supplier_dashboard_screen.dart';
import 'package:campus_kart/features/supplier/supplier_sign_in_screen.dart';

void main() {
  testWidgets('missing Clerk provider returns no auth without an assertion', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            expect(clerkAuthOrNull(context), isNull);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('session gate without Clerk offers recovery without crashing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: AuthenticatedSessionGate()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('shows the get started screen after splash', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    expect(find.byType(MyApp), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();

    expect(find.text('Get started'), findsOneWidget);
    expect(
      find.text('Private access • Staff and approved suppliers'),
      findsOneWidget,
    );
  });

  testWidgets('role selection opens the staff sign-in flow', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Choose how to sign in'), findsOneWidget);
    expect(find.text('Continue to sign in'), findsOneWidget);
    expect(find.text('Continue as supplier'), findsOneWidget);
    expect(find.text('Continue as administrator'), findsOneWidget);

    await tester.tap(find.text('Continue to sign in'));
    await tester.pumpAndSettle();
    expect(find.text('CampusKart sign in'), findsOneWidget);
    expect(find.bySemanticsLabel('College email'), findsOneWidget);
    expect(find.bySemanticsLabel('Password'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
  });

  testWidgets('server-approved roles map to their workspaces', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: campusWorkspaceForRole(CampusRole.staff)),
    );
    expect(find.byType(HomeScreen), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(home: campusWorkspaceForRole(CampusRole.supplier)),
    );
    expect(find.byType(SupplierDashboardScreen), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(home: campusWorkspaceForRole(CampusRole.administrator)),
    );
    expect(find.byType(AdminOrderOversightScreen), findsOneWidget);
  });

  testWidgets('restricted access screen exposes the network state accessibly', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: AccessRestrictedScreen(isNetworkIssue: true)),
    );

    expect(find.text('Campus Network Required'), findsOneWidget);
    expect(find.bySemanticsLabel('Campus network unavailable'), findsOneWidget);
    expect(find.bySemanticsLabel('Return to Sign In'), findsOneWidget);
  });

  testWidgets('supplier entry uses shared sign-in without preview access', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SupplierSignInScreen()));

    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.text('Supplier sign in'), findsOneWidget);
    expect(find.byType(SupplierDashboardScreen), findsNothing);
    expect(find.text('Sign In to Portal'), findsNothing);
  });

  testWidgets('supplier access opens the supplier sign-in entry', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: SupplierAccessScreen()));

    await tester.tap(find.text('Sign in with approved account'));
    await tester.pumpAndSettle();

    expect(find.byType(SupplierSignInScreen), findsOneWidget);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.byType(SupplierDashboardScreen), findsNothing);
  });

  testWidgets('administrator entry uses shared sign-in, not a role picker', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue as administrator'));
    await tester.pumpAndSettle();

    expect(find.byType(AdminSignInScreen), findsOneWidget);
    expect(find.byType(SignInScreen), findsOneWidget);
    expect(find.text('Administrator sign in'), findsOneWidget);
    expect(find.byType(AdminOrderOversightScreen), findsNothing);
  });

  testWidgets('session expired state explains the required next action', (
    tester,
  ) async {
    var continued = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SessionExpiredScreen(onContinue: () => continued = true),
      ),
    );

    expect(find.text('Your session has expired'), findsOneWidget);
    expect(find.bySemanticsLabel('Session expired'), findsOneWidget);
    await tester.tap(find.text('Return to sign in'));
    expect(continued, isTrue);
  });
}
