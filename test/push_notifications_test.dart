import 'dart:async';
import 'dart:convert';

import 'package:campus_kart/core/auth/campus_api_client.dart';
import 'package:campus_kart/core/notifications/push_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Messaging implements AndroidMessaging {
  bool allowed = true;
  bool initial = false;
  int prompts = 0;
  bool asked = false;
  bool grantOnRequest = false;
  @override
  Future<bool> claimHomePrompt() async {
    if (asked) return false;
    asked = true;
    return true;
  }

  int deleted = 0;
  String current = 'test-token-first-0123456789';
  final changes = StreamController<String>.broadcast(sync: true);
  final messages = StreamController<void>.broadcast(sync: true);
  final opens = StreamController<void>.broadcast(sync: true);
  @override
  bool get available => true;
  @override
  Future<void> initialize() async {}
  @override
  Stream<String> get rotations => changes.stream;
  @override
  Stream<void> get foreground => messages.stream;
  @override
  Stream<void> get taps => opens.stream;
  @override
  Future<bool> initialTap() async => initial;
  @override
  Future<bool> authorized({bool request = false}) async {
    if (request) {
      prompts++;
      if (grantOnRequest) allowed = true;
    }
    return allowed;
  }

  @override
  Future<String> token() async => current;
  @override
  Future<void> invalidate() async {
    deleted++;
  }
}

void main() {
  late _Messaging messaging;
  late PushNotifications push;
  late List<http.Request> requests;
  Completer<void>? block;
  late Completer<void> started;
  int responseCode = 200;

  setUp(() {
    messaging = _Messaging();
    requests = [];
    started = Completer<void>();
    block = null;
    responseCode = 200;
    push = PushNotifications(
      messaging: messaging,
      client: MockClient((request) async {
        requests.add(request);
        if (!started.isCompleted) started.complete();
        await block?.future;
        return http.Response('{}', responseCode);
      }),
    );
  });
  tearDown(() async {
    await push.dispose();
    await messaging.messages.close();
    await messaging.opens.close();
    await messaging.changes.close();
  });

  test(
    'launch tap waits for staff approval and events stop after logout',
    () async {
      messaging.initial = true;
      final events = <PushEvent>[];
      push.events.listen(events.add);
      await push.initialize();
      expect(events, isEmpty);
      await push.attach('one', () async => 'jwt');
      messaging.messages.add(null);
      messaging.opens.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(events, [
        PushEvent.openInbox,
        PushEvent.foreground,
        PushEvent.openInbox,
      ]);
      await push.stop();
      messaging.messages.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(events, hasLength(3));
      expect(push.owner, isNull);
    },
  );

  test(
    'first staff Home asks and registers on grant, never before approval',
    () async {
      messaging.allowed = false;
      messaging.grantOnRequest = true;
      await push.initialize();
      await push.onStaffHomeVisible();
      expect(messaging.asked, isFalse);
      await push.attach('one', () async => 'jwt');
      expect(messaging.prompts, 0);
      await push.onStaffHomeVisible();
      await push.onStaffHomeVisible();
      expect(messaging.prompts, 1);
      expect(requests.single.method, 'POST');
    },
  );

  test(
    'declining survives repeat Home and account switch, bell can retry',
    () async {
      messaging.allowed = false;
      await push.initialize();
      await push.attach('one', () async => 'jwt');
      await push.onStaffHomeVisible();
      await push.onStaffHomeVisible();
      await push.stop();
      await push.attach('two', () async => 'jwt2');
      await push.onStaffHomeVisible();
      expect(messaging.prompts, 1);
      expect(requests, isEmpty);
      messaging.grantOnRequest = true;
      await push.refresh(request: true);
      expect(messaging.prompts, 2);
      expect(requests.single.headers['Authorization'], 'Bearer jwt2');
    },
  );

  test(
    'existing grant skips the Home prompt even after later revocation',
    () async {
      await push.initialize();
      await push.attach('one', () async => 'jwt');
      await push.onStaffHomeVisible();
      messaging.allowed = false;
      await push.refresh();
      await push.onStaffHomeVisible();
      expect(messaging.prompts, 0);
      expect(requests.map((r) => r.method), ['POST', 'DELETE']);
    },
  );

  test('attachment alone never requests permission when denied', () async {
    messaging.allowed = false;
    await push.initialize();
    await push.attach('one', () async => 'jwt');
    expect(messaging.prompts, 0);
    await expectLater(
      push.refresh(request: true),
      throwsA(isA<CampusApiException>()),
    );
    expect(messaging.prompts, 1);
    expect(requests, isEmpty);
    messaging.allowed = true;
    await push.refresh();
    messaging.allowed = false;
    await push.refresh();
    expect(requests.map((r) => r.method), ['POST', 'DELETE']);
  });

  test(
    'rotation replaces the prior token and does not register twice',
    () async {
      await push.initialize();
      await push.attach('one', () async => 'jwt');
      final old = messaging.current;
      messaging.current = 'test-token-second-0123456789';
      messaging.changes.add(messaging.current);
      await push.refresh();
      await push.stop();
      expect(requests.map((r) => r.method), ['POST', 'POST', 'DELETE']);
      expect(jsonDecode(requests[1].body), {
        'token': messaging.current,
        'previousToken': old,
      });
      expect(jsonDecode(requests.last.body), {'token': messaging.current});
      expect(messaging.deleted, 1);
    },
  );

  test(
    'logout during registration cleans up before a second account registers',
    () async {
      await push.initialize();
      block = Completer<void>();
      final first = push.attach('one', () async => 'first');
      await started.future;
      final stopping = push.stop();
      final second = push.attach('two', () async => 'second');
      block!.complete();
      await Future.wait([first, stopping, second]);
      expect(requests.map((r) => r.method), ['POST', 'DELETE', 'POST']);
      expect(requests.map((r) => r.headers['Authorization']), [
        'Bearer first',
        'Bearer first',
        'Bearer second',
      ]);
      expect(push.owner, 'two');
    },
  );

  test(
    'provider setup failure retries on resume and cleanup survives API errors',
    () async {
      responseCode = 503;
      await push.initialize();
      await expectLater(
        push.attach('one', () async => 'jwt'),
        throwsA(isA<CampusApiException>()),
      );
      responseCode = 200;
      await push.refresh();
      responseCode = 503;
      await push.stop();
      expect(requests.map((r) => r.method), ['POST', 'POST', 'DELETE']);
      expect(messaging.deleted, 1);
    },
  );
}
