import 'package:flutter/services.dart';

const MethodChannel _beepChannel = MethodChannel('kasirdigital_3006/scanner_beep');

/// Plays a short cashier beep tone on barcode detection, falling back cleanly in tests.
Future<void> playScannerBeep() async {
  try {
    await _beepChannel.invokeMethod<void>('playBeep');
  } on MissingPluginException {
    await SystemSound.play(SystemSoundType.click);
  } on PlatformException {
    await SystemSound.play(SystemSoundType.click);
  }
}
