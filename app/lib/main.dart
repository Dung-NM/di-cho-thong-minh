import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'data/api_client.dart';
import 'data/firebase_push.dart';
import 'data/local_store.dart';
import 'data/phone_reminders.dart';
import 'data/push.dart';
import 'data/reminder.dart';
import 'data/session.dart';
import 'data/token_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    DiChoApp(
      session: Session(ApiClient(), SecureTokenStore(), deviceStore()),
      reminders: kIsWeb ? const NoReminders() : PhoneReminders(), // trang web đã đóng thì không báo được
      push: kIsWeb ? const NoPush() : FirebasePush(),
      live: true,
    ),
  );
}

/// Android gọi mỗi sáng khi tới giờ nhắc, app không hiện lên (ReminderReceiver.kt).
@pragma('vm:entry-point')
Future<void> remindMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    await runReminder(api: ApiClient(timeout: const Duration(seconds: 8)), tokens: SecureTokenStore(), local: deviceStore(), channels: const [PhoneChannel()]);
  } finally {
    await PhoneChannel.done();
  }
}
