import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:campus_kart/main.dart';
import 'package:campus_kart/core/auth/campus_account.dart';
import 'package:campus_kart/features/auth/access_restricted_screen.dart';
import 'package:campus_kart/features/auth/authenticated_session_gate.dart';
import 'package:campus_kart/features/admin/admin_order_oversight_screen.dart';
import 'package:campus_kart/features/home/home_screen.dart';
import 'package:campus_kart/features/supplier/supplier_dashboard_screen.dart';

void main() {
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
    expect(find.text('Choose your workspace'), findsOneWidget);
    expect(find.text('Continue to sign in'), findsOneWidget);
    expect(find.text('Continue as supplier'), findsOneWidget);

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
}
