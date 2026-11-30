import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ylicence/core/l10n/app_strings.dart';
import 'package:ylicence/core/models/models.dart';

class AlertNotificationService {
  AlertNotificationService._();
  static final AlertNotificationService instance = AlertNotificationService._();

  static const MethodChannel _channel =
      MethodChannel('com.fouassi.ylicence/notifications');
  static const String _prefLastSignature = 'ylicence_last_alert_notif_sig';
  static const String _prefPermAsked = 'ylicence_notif_perm_asked';

  void Function(String section)? _onOpenSection;
  bool _initialized = false;

  bool get isSupportedAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init({required void Function(String section) onOpenSection}) async {
    _onOpenSection = onOpenSection;
    if (!isSupportedAndroid) return;
    if (!_initialized) {
      _initialized = true;
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onNotificationTap') {
          final section = call.arguments?.toString();
          if (section != null && section.isNotEmpty) {
            _onOpenSection?.call(section);
          }
        }
      });
    }
    try {
      final initialSection =
          await _channel.invokeMethod<String>('consumeInitialSection');
      if (initialSection != null && initialSection.isNotEmpty) {
        _onOpenSection?.call(initialSection);
      }
    } catch (_) {}
  }

  Future<bool> hasPermission() async {
    if (!isSupportedAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    if (!isSupportedAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> cancelAll() async {
    if (!isSupportedAndroid) return;
    try {
      await _channel.invokeMethod('cancelAllNotifications');
    } catch (_) {}
  }

  Future<bool> showTestNotification(AppStrings s) async {
    if (!isSupportedAndroid) return false;
    final granted = await requestPermission();
    if (!granted) return false;
    try {
      await _channel.invokeMethod('showNotification', {
        'id': 9901,
        'title': s.t('test_notif_title'),
        'body': s.t('test_notif_body'),
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncAlerts({
    required List<AlertItem> alerts,
    required AppStrings strings,
    required String orgName,
    required bool enabled,
  }) async {
    if (!isSupportedAndroid) return;
    if (!enabled) {
      await cancelAll();
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    var permitted = await hasPermission();
    if (!permitted && !(prefs.getBool(_prefPermAsked) ?? false)) {
      await prefs.setBool(_prefPermAsked, true);
      permitted = await requestPermission();
    }
    if (!permitted) return;

    final unacked = alerts.where((a) => !a.isAcknowledged).toList();
    final now = DateTime.now();

    // Schedule reminders at J-7, J-1, J-0 (09:00 local time)
    final scheduled = <Map<String, dynamic>>[];
    for (final a in unacked) {
      for (final offsetDays in const [7, 1, 0]) {
        final fireDay = a.targetDate.subtract(Duration(days: offsetDays));
        final fireAt = DateTime(fireDay.year, fireDay.month, fireDay.day, 9, 0);
        if (!fireAt.isAfter(now)) continue;

        final kindLabel = strings.t('alert_${a.alertKind}');
        final whenLabel = switch (offsetDays) {
          0 => strings.t('today'),
          1 => 'demain',
          _ => 'dans ${offsetDays}j',
        };
        final id =
            ('${a.entityType}:${a.entityId}:${a.alertKind}:$offsetDays')
                .hashCode &
            0x7FFFFFFF;
        scheduled.add({
          'id': id,
          'triggerAtMillis': fireAt.millisecondsSinceEpoch,
          'title': '$orgName • $kindLabel',
          'body': '${a.title} ($whenLabel)',
        });
      }
    }

    scheduled.sort(
      (a, b) =>
          (a['triggerAtMillis'] as int).compareTo(b['triggerAtMillis'] as int),
    );
    final capped = scheduled.length > 40 ? scheduled.sublist(0, 40) : scheduled;

    try {
      await _channel.invokeMethod('syncScheduledNotifications', {
        'items': capped,
      });
    } catch (_) {}

    // Immediate summary notification once per day when urgent alerts exist (<= 7 days)
    final urgent = unacked.where((a) => a.daysRemaining <= 7).toList();
    if (urgent.isEmpty) return;

    final todayKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final sigItems = urgent
        .map((a) => '${a.entityType}:${a.entityId}:${a.alertKind}:${a.daysRemaining}')
        .toList()
      ..sort();
    final signature = '$todayKey|${sigItems.join(',')}';
    if (prefs.getString(_prefLastSignature) == signature) return;

    final first = urgent.first;
    final title = urgent.length == 1
        ? '$orgName • ${first.title}'
        : '$orgName • ${urgent.length} alertes urgentes';
    final body = urgent.length == 1
        ? _formatSingleAlertBody(first, strings)
        : '${first.title} (+${urgent.length - 1} autre${urgent.length - 1 > 1 ? 's' : ''})';

    try {
      await _channel.invokeMethod('showNotification', {
        'id': 9001,
        'title': title,
        'body': body,
      });
      await prefs.setString(_prefLastSignature, signature);
    } catch (_) {}
  }

  String _formatSingleAlertBody(AlertItem a, AppStrings s) {
    final kindLabel = s.t('alert_${a.alertKind}');
    final when = a.daysRemaining < 0
        ? '${-a.daysRemaining}${s.t('days_ago')}'
        : a.daysRemaining == 0
            ? s.t('today')
            : '${a.daysRemaining}${s.t('days_left')}';
    return '$kindLabel • $when';
  }
}
