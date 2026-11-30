import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class ScannerService {
  ScannerService._();
  static final ScannerService instance = ScannerService._();

  static const MethodChannel _channel =
      MethodChannel('com.fouassi.ylicence/scanner');

  bool get isSupportedAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<String?> scan({
    required String title,
    String mode = 'barcode',
  }) async {
    if (!isSupportedAndroid) return null;
    try {
      final result = await _channel.invokeMethod<String>('scan', {
        'title': title,
        'mode': mode,
      });
      final clean = result?.trim();
      return (clean == null || clean.isEmpty) ? null : clean;
    } catch (_) {
      return null;
    }
  }
}
