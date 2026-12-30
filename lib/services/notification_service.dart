import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/claim.dart';
import '../models/product.dart';

class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static void Function(String? payload)? _onTapCallback;

  static bool get _supportsLocal =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void> initialize({
    void Function(String? payload)? onNotificationTap,
  }) async {
    _onTapCallback = onNotificationTap;
    if (_initialized || !_supportsLocal) return;
    try {
      tz_data.initializeTimeZones();
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      );
      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (details) {
          _onTapCallback?.call(details.payload);
        },
      );
      _initialized = true;
    } catch (_) {}
  }

  static Future<void> syncWarrantyReminders({
    required List<Product> products,
    required WarrantyReminderSettings settings,
  }) async {
    if (!_supportsLocal || !_initialized) return;
    try {
      await _plugin.cancelAll();
      if (!settings.enabled) return;

      final now = DateTime.now();
      var nid = 200;
      for (final product in products) {
        final notifyDay = Product.dateOnly(product.warrantyEndDate)
            .subtract(Duration(days: settings.daysBeforeExpiry));
        final notifyAt = DateTime(
          notifyDay.year,
          notifyDay.month,
          notifyDay.day,
          9,
          0,
        );
        if (notifyAt.isAfter(now)) {
          await _plugin.zonedSchedule(
            id: nid++,
            title: 'Sắp hết bảo hành: ${product.name}',
            body:
                'Thiết bị còn ${settings.daysBeforeExpiry} ngày bảo hành. Hãy kiểm tra trước khi hết hạn.',
            scheduledDate: tz.TZDateTime.from(notifyAt, tz.local),
            notificationDetails: const NotificationDetails(
              android: AndroidNotificationDetails(
                'warranty_box_reminders',
                'Nhắc hạn bảo hành',
                importance: Importance.high,
                priority: Priority.high,
              ),
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            payload: product.id,
          );
        }
      }
    } catch (_) {}
  }

  static Future<void> showTestReminder(Product product) async {
    if (!_supportsLocal || !_initialized) return;
    try {
      await _plugin.show(
        id: 888,
        title: 'WarrantyBox • Nhắc hạn bảo hành',
        body: '${product.emoji} ${product.name}: ${product.remainingLabel()}',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'warranty_box_reminders',
            'Nhắc hạn bảo hành',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        payload: product.id,
      );
    } catch (_) {}
  }
}
