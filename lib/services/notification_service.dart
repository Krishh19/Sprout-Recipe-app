import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/cooking_timer.dart';

enum KitchenAlert { dinner, groceries, timers }

const kitchenChannel = MethodChannel('sprout/kitchen');

tz.TZDateTime nextReminder(tz.TZDateTime now, {required bool weekly}) {
  final days = weekly ? (DateTime.saturday - now.weekday) % 7 : 0;
  tz.TZDateTime at(int offset) => tz.TZDateTime(
    now.location,
    now.year,
    now.month,
    now.day + offset,
    weekly ? 10 : 18,
    weekly ? 0 : 30,
  );
  final first = at(days);
  return first.isAfter(now) ? first : at(days + (weekly ? 7 : 1));
}

class SproutNotificationService {
  ValueChanged<String>? onOpen;
  bool _zonesReady = false;
  String _pref(KitchenAlert kind) => 'sprout.reminders.${kind.name}';
  Future<bool> enabled(KitchenAlert kind) async =>
      (await SharedPreferences.getInstance()).getBool(_pref(kind)) ??
      (kind == KitchenAlert.timers);

  Future<bool> setAlert(KitchenAlert kind, bool value) async {
    await initialize();
    if (!_isInitialized) return false;
    final android = _notificationsPlugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (value &&
        android != null &&
        await android.requestNotificationsPermission() != true) {
      return false;
    }
    if (kind != KitchenAlert.timers) {
      final weekly = kind == KitchenAlert.groceries;
      final id = weekly ? 3102 : 3101;
      if (!value) {
        await _notificationsPlugin.cancel(id: id);
      } else {
        if (!_zonesReady) {
          zones.initializeTimeZones();
          _zonesReady = true;
        }
        final zone = await kitchenChannel.invokeMethod<String>('zone');
        final now = tz.TZDateTime.now(tz.getLocation(zone!));
        await _notificationsPlugin.zonedSchedule(
          id: id,
          title: weekly ? 'Ready for the weekend shop?' : 'What’s for dinner?',
          body: weekly
              ? 'Review your Sprout shopping list.'
              : 'Find a recipe with what’s in your kitchen.',
          payload: weekly ? 'groceries' : 'explore',
          scheduledDate: nextReminder(now, weekly: weekly),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'sprout_plans',
              'Kitchen reminders',
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: weekly
              ? DateTimeComponents.dayOfWeekAndTime
              : DateTimeComponents.time,
        );
      }
    }
    return (await SharedPreferences.getInstance()).setBool(_pref(kind), value);
  }

  Future<void> connect(ValueChanged<String> open) async {
    onOpen = open;
    kitchenChannel.setMethodCallHandler((call) async {
      if (call.method == 'shortcut') await _launch();
    });
    try {
      await _launch();
      await initialize();
      if (!_isInitialized) return;
      final launch = await _notificationsPlugin
          .getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true) {
        final payload = launch?.notificationResponse?.payload;
        if (payload != null) onOpen?.call(payload);
      }
    } on PlatformException catch (e) {
      debugPrint('Kitchen shortcut: ${e.code}');
    } on MissingPluginException {
      return;
    }
  }

  Future<void> _launch() async {
    final action = await kitchenChannel.invokeMethod<String>('launch');
    if (action != null) onOpen?.call(action);
  }

  Future<void> updateGroceries(int count) async {
    try {
      await kitchenChannel.invokeMethod<void>('shopping', count);
    } on MissingPluginException {
      return;
    } on PlatformException catch (e) {
      debugPrint('Widget update: ${e.code}');
    }
  }

  static final SproutNotificationService _instance =
      SproutNotificationService._internal();
  factory SproutNotificationService() => _instance;
  SproutNotificationService._internal();

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  static const String _pantryChannelId = 'sprout_pantry_expiry_channel';
  static const String _pantryChannelName = 'Pantry Freshness';
  static const String _pantryChannelDesc =
      'Reminders for ingredients nearing expiration';

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const DarwinInitializationSettings iosSettings =
          DarwinInitializationSettings(
            requestAlertPermission: true,
            requestBadgePermission: true,
            requestSoundPermission: true,
          );

      const InitializationSettings settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _notificationsPlugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          final action = response.payload;
          if (action != null) onOpen?.call(action);
        },
      );

      _isInitialized = true;
    } catch (e) {
      debugPrint(
        'NotificationService init error (running on unsupported platform or test): $e',
      );
    }
  }

  Future<void> _timerOperations = Future.value();
  bool _askedForPermission = false;

  Future<bool> needsExactAlarmAccess() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    await initialize();
    if (!_isInitialized) return false;
    try {
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.canScheduleExactNotifications() == false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestExactAlarmAccess() async {
    try {
      final android = _notificationsPlugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      return await android?.requestExactAlarmsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  void syncTimer(CookingTimer timer, {required String recipeTitle}) {
    _timerOperations = _timerOperations.then((_) async {
      try {
        if (kIsWeb ||
            (defaultTargetPlatform != TargetPlatform.android &&
                defaultTargetPlatform != TargetPlatform.iOS)) {
          return;
        }
        await initialize();
        if (!_isInitialized) return;
        await _notificationsPlugin.cancel(id: timer.notificationId);
        final liveId = timer.notificationId + 1000100000;
        if (defaultTargetPlatform == TargetPlatform.android) {
          await _notificationsPlugin.cancel(id: liveId);
        }
        final deadline = timer.deadline;
        if (deadline == null || !await enabled(KitchenAlert.timers)) return;

        final android = _notificationsPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        if (android != null && !_askedForPermission) {
          _askedForPermission = true;
          await android.requestNotificationsPermission();
        }
        final exact = await android?.canScheduleExactNotifications() ?? false;
        if (!deadline.isAfter(DateTime.now())) return;
        await _notificationsPlugin.zonedSchedule(
          id: timer.notificationId,
          payload: 'cooking',
          title: 'Timer finished',
          body: '$recipeTitle · ${timer.label}',
          scheduledDate: tz.TZDateTime.from(deadline, tz.UTC),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'sprout_timer_completion',
              'Cooking timer alerts',
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(
              presentSound: true,
              presentAlert: true,
            ),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
        );
        if (android != null) {
          final remaining = deadline.difference(DateTime.now()).inMilliseconds;
          if (remaining <= 0) return;
          await _notificationsPlugin.show(
            id: liveId,
            title: recipeTitle,
            body: timer.label,
            payload: 'cooking',
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'sprout_live_timer',
                'Live cooking timers',
                importance: Importance.low,
                priority: Priority.low,
                ongoing: true,
                autoCancel: false,
                onlyAlertOnce: true,
                playSound: false,
                enableVibration: false,
                when: deadline.millisecondsSinceEpoch,
                showWhen: true,
                usesChronometer: true,
                chronometerCountDown: true,
                timeoutAfter: remaining,
              ),
            ),
          );
        }
      } catch (error) {
        debugPrint('Could not schedule cooking timer: $error');
      }
    });
  }

  /// Cancels an active notification by ID.
  Future<void> cancel(int id) async {
    try {
      await _notificationsPlugin.cancel(id: id);
    } catch (_) {}
  }

  /// Shows a notification when ingredients in the pantry are expiring soon.
  Future<void> showPantryExpiryAlert({
    int id = 2001,
    required List<String> expiringItems,
  }) async {
    if (!_isInitialized) await initialize();
    if (expiringItems.isEmpty) return;

    try {
      final itemsStr = expiringItems.take(3).join(', ');
      final title = '🌱 Use them before they spoil!';
      final body =
          '$itemsStr ${expiringItems.length > 3 ? '+more' : ''} are expiring soon. Check recipes you can make!';

      const androidDetails = AndroidNotificationDetails(
        _pantryChannelId,
        _pantryChannelName,
        channelDescription: _pantryChannelDesc,
        importance: Importance.defaultImportance,
        priority: Priority.defaultPriority,
      );

      const iosDetails = DarwinNotificationDetails();
      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      await _notificationsPlugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (e) {
      debugPrint('showPantryExpiryAlert error: $e');
    }
  }
}
