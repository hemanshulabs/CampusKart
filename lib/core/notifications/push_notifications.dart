import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../auth/campus_api_client.dart';
import '../config/runtime_config.dart';

/// Only the event type crosses this boundary. Order details come from the API.
class AndroidMessaging {
  bool get available =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  Future<void> initialize() async {
    await Firebase.initializeApp();
  }

  Stream<String> get rotations => FirebaseMessaging.instance.onTokenRefresh;
  Stream<void> get foreground => FirebaseMessaging.onMessage.map((_) {});
  Stream<void> get taps => FirebaseMessaging.onMessageOpenedApp.map((_) {});
  Future<bool> initialTap() async =>
      await FirebaseMessaging.instance.getInitialMessage() != null;
  // Android reports both "never asked" and "denied" as unauthorized.
  // Keep an empty installation-wide marker, independent of the signed-in user.
  Future<bool> claimHomePrompt() async {
    final directory = await getApplicationSupportDirectory();
    final marker = File('${directory.path}/notification-permission-asked');
    try {
      await marker.create(exclusive: true);
      return true;
    } on PathExistsException {
      return false;
    }
  }

  Future<bool> authorized({bool request = false}) async {
    final messaging = FirebaseMessaging.instance;
    final settings = request
        ? await messaging.requestPermission()
        : await messaging.getNotificationSettings();
    return settings.authorizationStatus == AuthorizationStatus.authorized;
  }

  Future<String?> token() => FirebaseMessaging.instance.getToken();
  Future<void> invalidate() => FirebaseMessaging.instance.deleteToken();
}

enum PushEvent { foreground, openInbox }

class PushNotifications {
  PushNotifications({AndroidMessaging? messaging, http.Client? client})
    : _messaging = messaging ?? AndroidMessaging(),
      _client = client ?? http.Client();
  static final instance = PushNotifications();
  final AndroidMessaging _messaging;
  final http.Client _client;
  final _events = StreamController<PushEvent>.broadcast();
  Stream<PushEvent> get events => _events.stream;
  bool Function()? refreshVisibleInbox;

  StreamSubscription<String>? _rotation;
  StreamSubscription<void>? _foreground;
  StreamSubscription<void>? _opened;
  Future<String> Function()? _session;
  String? _deviceToken;
  String? _owner;
  String? get owner => _owner;
  bool _ready = false;
  bool _pendingTap = false;
  int _generation = 0;
  Future<void> _tail = Future.value();
  final _endpoint = Uri.parse(
    '${RuntimeConfig.apiBaseUrl}/notifications/devices',
  );

  Future<void> initialize() async {
    if (!_messaging.available || _ready) return;
    try {
      await _messaging.initialize();
      _ready = true;
      _foreground = _messaging.foreground.listen((_) {
        if (_owner != null) _events.add(PushEvent.foreground);
      });
      _opened = _messaging.taps.listen((_) => _open());
      if (await _messaging.initialTap()) _open();
    } catch (_) {
      debugPrint(
        'Optional Android notifications unavailable. The order inbox remains active.',
      );
    }
  }

  void _open() {
    _pendingTap = _owner == null;
    if (!_pendingTap) _events.add(PushEvent.openInbox);
  }

  // Serialize device writes. Logout follows an in-flight registration and
  // finishes before any new account can register the same installation.
  Future<void> _enqueue(Future<void> Function() task) {
    final operation = _tail.then((_) => task());
    _tail = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> attach(String owner, Future<String> Function() session) async {
    if (!_ready) return;
    if (_owner != null && _owner != owner) unawaited(stop());
    _owner = owner;
    _session = session;
    if (_pendingTap) _open();
    await refresh();
  }

  Future<void> onStaffHomeVisible() async {
    if (!_ready || _owner == null) return;
    final generation = _generation;
    try {
      final allowed = await _messaging.authorized();
      if (generation != _generation) return;
      final firstVisit = await _messaging.claimHomePrompt();
      if (generation != _generation || allowed || !firstVisit) return;
      await refresh(request: true);
    } catch (_) {
      // Declining push or a registration failure must never block shopping.
      // The Notifications bell remains available for a manual retry.
    }
  }

  Future<void> refresh({bool request = false}) async {
    if (!_ready) {
      if (!request) return;
      throw const CampusApiException(
        'Push notifications still need setup. Your in-app order inbox remains available.',
      );
    }
    if (_session == null) {
      if (!request) return;
      throw const CampusApiException(
        'Sign in with an approved staff account to enable notifications.',
      );
    }
    final generation = _generation;
    final allowed = await _messaging.authorized(request: request);
    if (generation != _generation) return;
    if (!allowed) {
      await _rotation?.cancel();
      _rotation = null;
      await _enqueue(() => _remove(generation));
      if (request) {
        throw const CampusApiException(
          'Notifications are disabled. Allow CampusKart notifications in Android settings.',
        );
      }
      return;
    }
    _rotation ??= _messaging.rotations.listen(
      (token) {
        unawaited(
          _enqueue(() => _register(token, generation)).catchError((Object _) {
            debugPrint('Push registration will retry on resume.');
          }),
        );
      },
      onError: (Object _) {
        debugPrint('Push token refresh unavailable.');
      },
    );
    await _enqueue(() async {
      if (generation != _generation) return;
      final token = await _messaging.token();
      if (token == null || token.isEmpty) {
        throw const CampusApiException(
          'Device registration is not ready. Please retry.',
        );
      }
      await _register(token, generation);
    });
  }

  Map<String, String> _headers(String jwt) => {
    'Authorization': 'Bearer $jwt',
    'Content-Type': 'application/json',
  };

  Future<void> _register(String token, int generation) async {
    final session = _session;
    if (session == null || generation != _generation || token == _deviceToken) {
      return;
    }
    final jwt = await session();
    if (generation != _generation) return;
    final response = await _client
        .post(
          _endpoint,
          headers: _headers(jwt),
          body: jsonEncode({
            'token': token,
            if (_deviceToken != null) 'previousToken': _deviceToken,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw CampusApiException(
        'Push registration failed. Please retry later.',
        statusCode: response.statusCode,
      );
    }
    // stop() runs its cleanup in this same queue, even if it began during POST.
    _deviceToken = token;
  }

  Future<void> _remove(int generation) async {
    if (generation != _generation || _session == null || _deviceToken == null) {
      return;
    }
    await _unregister(_session!, _deviceToken!);
    _deviceToken = null;
  }

  Future<void> _unregister(
    Future<String> Function() session,
    String token,
  ) async {
    final jwt = await session();
    final response = await _client
        .delete(
          _endpoint,
          headers: _headers(jwt),
          body: jsonEncode({'token': token}),
        )
        .timeout(const Duration(seconds: 5));
    if (response.statusCode != 200) {
      throw const CampusApiException('Device removal unavailable.');
    }
  }

  Future<void> stop() {
    ++_generation;
    _pendingTap = false;
    _owner = null;
    final session = _session;
    _session = null;
    final rotation = _rotation;
    _rotation = null;
    return _enqueue(() async {
      try {
        await rotation?.cancel();
        if (session != null && _deviceToken != null) {
          await _unregister(session, _deviceToken!);
        }
      } catch (_) {
        debugPrint('Server device removal unavailable.');
      } finally {
        _deviceToken = null;
      }
      if (_ready && session != null) {
        try {
          await _messaging.invalidate().timeout(const Duration(seconds: 5));
        } catch (_) {
          debugPrint('Device token cleanup unavailable.');
        }
      }
    });
  }

  Future<void> dispose() async {
    await stop();
    await _foreground?.cancel();
    await _opened?.cancel();
    await _events.close();
    _client.close();
  }
}
