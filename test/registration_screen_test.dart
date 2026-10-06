import 'dart:async';
import 'dart:convert';
import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/features/auth/data/registration_identity.dart';
import 'package:campus_kart/features/auth/data/registration_repository.dart';
import 'package:campus_kart/features/auth/get_started_screen.dart';
import 'package:campus_kart/features/auth/registration_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Identity extends RegistrationIdentity {
  int starts = 0;
  int verifications = 0;
  int resends = 0;
  int signOuts = 0;
  bool badCode = false;
  bool signOutFailure = false;
  @override
  Future<bool> start({
    required String name,
    required String email,
    required String password,
  }) async {
    starts++;
    return false;
  }

  @override
  Future<void> verify(String code) async {
    verifications++;
    if (badCode) throw StateError('Incorrect verification code');
  }

  @override
  Future<void> resend() async {
    resends++;
  }

  @override
  Future<String> token() async => 'verified-token';
  @override
  Future<void> signOut() async {
    signOuts++;
    if (signOutFailure) throw StateError('Unable to sign out');
  }
}

class _Repository extends RegistrationRepository {
  RegistrationAccount? account;
  Object? failure;
  Completer<RegistrationAccount>? pending;
  int submissions = 0;
  String? role;
  String? organization;
  @override
  Future<RegistrationAccount?> status(String token) async {
    if (failure != null) throw failure!;
    return account;
  }

  @override
  Future<RegistrationAccount> submit(
    String token, {
    required String role,
    required String displayName,
    String? organizationName,
  }) async {
    expect(token, 'verified-token');
    submissions++;
    this.role = role;
    organization = organizationName;
    if (failure != null) throw failure!;
    return pending != null
        ? pending!.future
        : RegistrationAccount(
            role: role,
            status: 'pending',
            organizationStatus: role == 'supplier' ? 'pending' : null,
          );
  }
}

Widget _screen(
  _Identity identity,
  _Repository repository, {
  bool supplier = false,
  bool authenticated = false,
  VoidCallback? approved,
}) => MaterialApp(
  home: RegistrationScreen(
    identity: identity,
    repository: repository,
    supplier: supplier,
    authenticated: authenticated,
    onApproved: approved,
  ),
);
Finder _input(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);
Future<void> _fill(WidgetTester tester, {bool supplier = false}) async {
  await tester.enterText(_input('Full name'), 'Test Contact');
  if (supplier) {
    await tester.enterText(_input('Supplier organization name'), 'Test Store');
  }
  await tester.enterText(_input('Email'), 'test@example.test');
  await tester.enterText(_input('Password'), 'Test-password-42');
  await tester.enterText(_input('Confirm password'), 'Test-password-42');
  await tester.ensureVisible(find.text('Create account'));
  await tester.tap(find.text('Create account'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('staff verifies email before submitting pending request', (
    tester,
  ) async {
    final identity = _Identity();
    final repository = _Repository();
    await tester.pumpWidget(_screen(identity, repository));
    await _fill(tester);
    expect(identity.starts, 1);
    expect(repository.submissions, 0);
    await tester.enterText(_input('Email verification code'), '123456');
    await tester.tap(find.text('Verify email and submit'));
    await tester.pumpAndSettle();
    expect(identity.verifications, 1);
    expect(repository.role, 'staff');
    expect(find.text('Awaiting administrator approval'), findsOneWidget);
    expect(find.text('Sign out'), findsOneWidget);
  });
  testWidgets('supplier submits organization and stays pending', (
    tester,
  ) async {
    final identity = _Identity();
    final repository = _Repository();
    await tester.pumpWidget(_screen(identity, repository, supplier: true));
    await _fill(tester, supplier: true);
    await tester.enterText(_input('Email verification code'), '123456');
    await tester.tap(find.text('Verify email and submit'));
    await tester.pumpAndSettle();
    expect(repository.role, 'supplier');
    expect(repository.organization, 'Test Store');
    expect(find.text('Awaiting administrator approval'), findsOneWidget);
  });
  testWidgets('wrong code preserves form and resend is available', (
    tester,
  ) async {
    final identity = _Identity()..badCode = true;
    final repository = _Repository();
    await tester.pumpWidget(_screen(identity, repository));
    await _fill(tester);
    await tester.enterText(_input('Email verification code'), '123456');
    await tester.tap(find.text('Verify email and submit'));
    await tester.pumpAndSettle();
    expect(repository.submissions, 0);
    expect(find.text('Incorrect verification code'), findsOneWidget);
    await tester.tap(find.text('Resend code'));
    await tester.pumpAndSettle();
    expect(identity.resends, 1);
    identity.badCode = false;
    await tester.tap(find.text('Verify email and submit'));
    await tester.pumpAndSettle();
    expect(repository.submissions, 1);
  });
  testWidgets('failed save retries without recreating Clerk account', (
    tester,
  ) async {
    final identity = _Identity();
    final repository = _Repository()
      ..failure = const CampusApiException('Service unavailable');
    await tester.pumpWidget(_screen(identity, repository));
    await _fill(tester);
    await tester.enterText(_input('Email verification code'), '123456');
    await tester.tap(find.text('Verify email and submit'));
    await tester.pumpAndSettle();
    expect(find.text('Service unavailable'), findsOneWidget);
    repository.failure = null;
    await tester.tap(find.text('Submit access request'));
    await tester.pumpAndSettle();
    expect(identity.starts, 1);
    expect(identity.verifications, 1);
    expect(repository.submissions, 2);
  });
  testWidgets(
    'existing pending registration refreshes into approved workspace',
    (tester) async {
      var approved = 0;
      final repository = _Repository()
        ..account = const RegistrationAccount(
          role: 'supplier',
          status: 'active',
          organizationStatus: 'pending',
        );
      await tester.pumpWidget(
        _screen(
          _Identity(),
          repository,
          authenticated: true,
          approved: () => approved++,
        ),
      );
      await tester.pumpAndSettle();
      expect(approved, 0);
      expect(
        find.text('Awaiting supplier organization approval'),
        findsOneWidget,
      );
      repository.account = const RegistrationAccount(
        role: 'supplier',
        status: 'active',
        organizationStatus: 'active',
      );
      await tester.tap(find.text('Check approval status'));
      await tester.pumpAndSettle();
      expect(approved, 1);
    },
  );
  testWidgets('restored status failure does not allow duplicate application', (
    tester,
  ) async {
    final repository = _Repository()
      ..failure = const CampusApiException('Offline');
    await tester.pumpWidget(
      _screen(_Identity(), repository, authenticated: true),
    );
    await tester.pumpAndSettle();
    expect(find.text('Submit access request'), findsNothing);
    repository.failure = null;
    repository.account = const RegistrationAccount(
      role: 'staff',
      status: 'deactivated',
    );
    await tester.tap(find.text('Retry status check'));
    await tester.pumpAndSettle();
    expect(find.text('Access is deactivated'), findsOneWidget);
    expect(find.text('Submit access request'), findsNothing);
  });
  testWidgets('pending submit blocks duplicates and back dismissal', (
    tester,
  ) async {
    final identity = _Identity();
    final repository = _Repository()
      ..pending = Completer<RegistrationAccount>();
    await tester.pumpWidget(_screen(identity, repository));
    await _fill(tester);
    await tester.enterText(_input('Email verification code'), '123456');
    await tester.tap(find.text('Verify email and submit'));
    await tester.pump();
    expect(repository.submissions, 1);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Submit access request'),
          )
          .onPressed,
      isNull,
    );
    expect(
      await Navigator.of(
        tester.element(find.byType(RegistrationScreen)),
      ).maybePop(),
      isTrue,
    );
    expect(find.byType(RegistrationScreen), findsOneWidget);
    repository.pending!.complete(
      const RegistrationAccount(role: 'staff', status: 'pending'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Awaiting administrator approval'), findsOneWidget);
  });
  testWidgets('sign out failure retains request and success clears routes', (
    tester,
  ) async {
    final identity = _Identity()..signOutFailure = true;
    final repository = _Repository()
      ..account = const RegistrationAccount(role: 'staff', status: 'pending');
    await tester.pumpWidget(_screen(identity, repository, authenticated: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to sign out'), findsOneWidget);
    identity.signOutFailure = false;
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(find.byType(GetStartedScreen), findsOneWidget);
    expect(find.byType(RegistrationScreen), findsNothing);
  });
  testWidgets('blank registration never creates identity', (tester) async {
    final identity = _Identity();
    await tester.pumpWidget(_screen(identity, _Repository()));
    await tester.ensureVisible(find.text('Create account'));
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(identity.starts, 0);
    expect(find.text('Enter a valid email.'), findsOneWidget);
  });
  test(
    'registration repository sends authenticated bounded profile only',
    () async {
      final repository = RegistrationRepository(
        client: MockClient((request) async {
          expect(request.headers['Authorization'], 'Bearer token');
          expect(request.url.path.endsWith('/registration'), isTrue);
          expect(jsonDecode(request.body), {
            'role': 'supplier',
            'displayName': 'Contact',
            'organizationName': 'Store',
          });
          return http.Response(
            jsonEncode({
              'account': {
                'role': 'supplier',
                'status': 'pending',
                'organizationStatus': 'pending',
              },
            }),
            201,
          );
        }),
      );
      expect(
        (await repository.submit(
          'token',
          role: 'supplier',
          displayName: ' Contact ',
          organizationName: ' Store ',
        )).approved,
        isFalse,
      );
    },
  );
}
