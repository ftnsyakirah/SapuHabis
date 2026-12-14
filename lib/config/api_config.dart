import 'package:flutter/foundation.dart';

class ApiConfig {
  /// Where your Python backend runs.
  ///  - Android emulator : http://10.0.2.2:8000  (10.0.2.2 = your computer)
  ///  - iOS simulator / web / desktop : http://localhost:8000
  ///  - real phone : your computer's Wi-Fi IP, passed when running:
  ///      flutter run --dart-define=API_URL=http://192.168.1.10:8000
  static String get baseUrl {
    const override = String.fromEnvironment('API_URL');
    if (override.isNotEmpty) return override;
    if (kIsWeb) return 'http://localhost:8000';
    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }
}