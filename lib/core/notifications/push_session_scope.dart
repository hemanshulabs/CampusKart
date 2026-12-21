import 'dart:async';
import 'package:flutter/material.dart';
import '../auth/clerk_context.dart';
import 'push_notifications.dart';

class PushSessionScope extends StatefulWidget {
  const PushSessionScope({
    super.key,
    required this.child,
    required this.openInbox,
  });
  final Widget child;
  final VoidCallback openInbox;
  @override
  State<PushSessionScope> createState() => _PushSessionScopeState();
}

class _PushSessionScopeState extends State<PushSessionScope>
    with WidgetsBindingObserver {
  final _push = PushNotifications.instance;
  String? _userId;
  late final StreamSubscription<PushEvent> _updates;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updates = _push.events.listen((event) {
      final owner = _userId;
      if (!mounted || owner == null || owner != _push.owner) return;
      if (_push.refreshVisibleInbox?.call() == true) return;
      void open() {
        if (mounted && owner == _userId && owner == _push.owner) {
          widget.openInbox();
        }
      }

      if (event == PushEvent.openInbox) {
        WidgetsBinding.instance.addPostFrameCallback((_) => open());
        WidgetsBinding.instance.ensureVisualUpdate();
      } else {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: const Text('An order update is available.'),
            action: SnackBarAction(label: 'Open inbox', onPressed: open),
          ),
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final userId = clerkAuthOrNull(context, listen: true)?.user?.id;
    if (_userId != null &&
        userId != _userId &&
        _push.owner != null &&
        _push.owner != userId) {
      unawaited(_push.stop());
    }
    _userId = userId;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        _userId != null &&
        _userId == _push.owner) {
      unawaited(
        _push.refresh().catchError((Object _) {
          debugPrint(
            'Push refresh unavailable. The in-app inbox remains active.',
          );
        }),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updates.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
