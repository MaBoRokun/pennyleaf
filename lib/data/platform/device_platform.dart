import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:local_auth/local_auth.dart';
import 'package:share_plus/share_plus.dart';
import 'package:timezone/data/latest_all.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import 'platform.dart';

final class DeviceFiles implements FileGateway {
  const DeviceFiles();

  @override
  Future<Uint8List?> pick() async {
    // No extension filter: Android has no MIME type for backup files, and a
    // filter would grey them out.
    final file = await FilePicker.pickFile();
    return file?.readAsBytes();
  }

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async =>
      await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: mimeType,
      ) !=
      null;

  @override
  Future<void> share(String name, Uint8List bytes, String mimeType) =>
      SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(bytes, mimeType: mimeType)],
          fileNameOverrides: [name],
        ),
      );
}

final class LocalDeviceAuth implements DeviceAuth {
  LocalDeviceAuth();

  final _auth = LocalAuthentication();

  @override
  Future<bool> canAuthenticate() async {
    try {
      return await _auth.isDeviceSupported();
    } on Exception {
      return false;
    }
  }

  @override
  Future<AuthOutcome> authenticate(String reason) async {
    try {
      final passed = await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
      return passed ? AuthOutcome.success : AuthOutcome.cancelled;
    } on LocalAuthException catch (e) {
      return switch (e.code) {
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled ||
        LocalAuthExceptionCode.timeout ||
        LocalAuthExceptionCode.authInProgress => AuthOutcome.cancelled,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => AuthOutcome.lockedOut,
        LocalAuthExceptionCode.noCredentialsSet => AuthOutcome.noCredentials,
        _ => AuthOutcome.unavailable,
      };
    }
  }
}

final class DeviceScreenPrivacy implements ScreenPrivacy {
  const DeviceScreenPrivacy();

  static const _channel = MethodChannel('pennyleaf/privacy');

  @override
  Future<void> setHidden({required bool hidden}) async {
    try {
      await _channel.invokeMethod<void>('setHidden', hidden);
    } on MissingPluginException {
      // iOS has no such call. There the app covers itself when it becomes
      // inactive, which is before the system takes its picture.
    }
  }
}

final class DeviceReminders implements Reminders {
  DeviceReminders();

  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  Future<void> _initialize() => _ready ??= () async {
    // The full list, because older systems still report names like Europe/Kiev.
    zones.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }();

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails('reminders', 'Reminders'),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<bool> requestPermission() async {
    await _initialize();
    return await _android?.requestNotificationsPermission() ??
        await _ios?.requestPermissions(alert: true, sound: true) ??
        false;
  }

  @override
  Future<bool> isAllowed() async {
    await _initialize();
    return await _android?.areNotificationsEnabled() ??
        (await _ios?.checkPermissions())?.isEnabled ??
        false;
  }

  @override
  Future<void> show(Reminder r) async {
    await _initialize();
    await _plugin.show(
      id: r.id,
      title: r.title,
      body: r.body,
      notificationDetails: _details,
    );
  }

  @override
  Future<void> schedule(List<Reminder> reminders) async {
    await _initialize();
    await _plugin.cancelAllPendingNotifications();
    if (reminders.isEmpty) return;
    // Read each time: the user may have travelled since the last call.
    final zone = await FlutterTimezone.getLocalTimezone();
    final location = tz.timeZoneDatabase.locations[zone.identifier] ?? tz.UTC;
    for (final r in reminders) {
      final at = r.at!;
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        scheduledDate: tz.TZDateTime(
          location,
          at.year,
          at.month,
          at.day,
          at.hour,
          at.minute,
        ),
        notificationDetails: _details,
        // Exact alarms need a special permission that this use does not merit.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
