import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/config/app_config.dart';

void main() {
  setUp(() => dotenv.loadFromString(envString: '', isOptional: true));
  tearDown(() {
    dotenv.loadFromString(envString: '', isOptional: true);
    debugDefaultTargetPlatformOverride = null;
  });

  test('plain Android Run uses the GymAI emulator port for all endpoints', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AppConfig.apiBaseUrl, 'http://10.0.2.2:3001/api');
    expect(AppConfig.socketBaseUrl, 'http://10.0.2.2:3001');
    expect(AppConfig.backendHealthCheckUrl, 'http://10.0.2.2:3001/api/health');
  });

  for (final platform in [
    TargetPlatform.windows,
    TargetPlatform.iOS,
    TargetPlatform.macOS,
  ]) {
    test('$platform uses the host loopback for plain Run', () {
      debugDefaultTargetPlatformOverride = platform;
      expect(AppConfig.apiBaseUrl, 'http://127.0.0.1:3001/api');
      expect(AppConfig.socketBaseUrl, 'http://127.0.0.1:3001');
    });
  }

  test('desktop normalizes emulator aliases without changing ports or paths', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    dotenv.loadFromString(
      envString:
          'API_BASE_URL=http://10.0.2.2:3001/api/\nSOCKET_BASE_URL=http://10.0.2.2:3001\nBACKEND_HEALTHCHECK_URL=http://10.0.2.2:3001/api/health',
    );
    expect(AppConfig.apiBaseUrl, 'http://127.0.0.1:3001/api');
    expect(AppConfig.socketBaseUrl, 'http://127.0.0.1:3001');
    expect(AppConfig.backendHealthCheckUrl, 'http://127.0.0.1:3001/api/health');
  });

  test('Android preserves explicit loopback for adb reverse', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    dotenv.loadFromString(envString: 'API_BASE_URL=http://127.0.0.1:3001/api');
    expect(AppConfig.apiBaseUrl, 'http://127.0.0.1:3001/api');
    expect(AppConfig.socketBaseUrl, 'http://127.0.0.1:3001');
  });

  test(
    'custom and remote API settings determine socket and health fallbacks',
    () {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      dotenv.loadFromString(envString: 'API_BASE_URL=https://api.example.com/v2/');
      expect(AppConfig.apiBaseUrl, 'https://api.example.com/v2');
      expect(AppConfig.socketBaseUrl, 'https://api.example.com');
      expect(
        AppConfig.backendHealthCheckUrl,
        'https://api.example.com/v2/health',
      );
    },
  );
}
