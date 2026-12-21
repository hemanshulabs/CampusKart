import 'package:flutter/material.dart';

import 'app/campus_kart_app.dart';
import 'core/notifications/push_notifications.dart';

export 'app/campus_kart_app.dart' show MyApp;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PushNotifications.instance.initialize();
  runApp(const CampusKartApp());
}
