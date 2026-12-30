import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/theme.dart';
import 'screens/main_shell.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.initialize(
    onNotificationTap: openWarrantyFromNotification,
  );
  runApp(const ProviderScope(child: WarrantyBoxApp()));
}

class WarrantyBoxApp extends StatelessWidget {
  const WarrantyBoxApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WarrantyBox',
      debugShowCheckedModeBanner: false,
      navigatorKey: rootNavigatorKey,
      theme: AppTheme.light,
      home: const MainShell(),
    );
  }
}
