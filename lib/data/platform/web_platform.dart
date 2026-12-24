import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'platform.dart';

/// Files in a browser: saving is a download, and sharing does the same.
final class WebFiles implements FileGateway {
  const WebFiles();

  @override
  Future<Uint8List?> pick() async =>
      (await FilePicker.pickFile())?.readAsBytes();

  @override
  Future<bool> save(String name, Uint8List bytes, String mimeType) async {
    await FilePicker.saveFile(fileName: name, bytes: bytes, mimeType: mimeType);
    return true;
  }

  @override
  Future<void> share(String name, Uint8List bytes, String mimeType) =>
      save(name, bytes, mimeType);
}

final class NoDeviceAuth implements DeviceAuth {
  const NoDeviceAuth();

  @override
  Future<bool> canAuthenticate() async => false;

  @override
  Future<AuthOutcome> authenticate(String reason) async =>
      AuthOutcome.unavailable;
}

final class NoScreenPrivacy implements ScreenPrivacy {
  const NoScreenPrivacy();

  @override
  Future<void> setHidden({required bool hidden}) async {}
}

final class NoReminders implements Reminders {
  const NoReminders();

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<bool> isAllowed() async => false;

  @override
  Future<void> show(Reminder reminder) async {}

  @override
  Future<void> schedule(List<Reminder> reminders) async {}
}
