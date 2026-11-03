import 'package:flutter_test/flutter_test.dart';
import 'package:gymaipro/services/backend_reachability_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'health probe uses NestJS health and sends no legacy authentication headers',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/health');
        expect(request.headers.containsKey('apikey'), isFalse);
        expect(request.headers.containsKey('authorization'), isFalse);
        return http.Response('{"status":"ok"}', 200);
      });
      expect(
        await BackendReachabilityService.isBackendReachable(client: client),
        isTrue,
      );
    },
  );

  for (final status in [401, 404, 500, 503]) {
    test('HTTP $status cannot be reported as a healthy backend', () async {
      var count = 0;
      final client = MockClient((request) async {
        count++;
        return http.Response('{}', status);
      });
      expect(
        await BackendReachabilityService.isBackendReachable(client: client),
        isFalse,
      );
      expect(count, 1);
    });
  }

  test('network failures are reported as unavailable', () async {
    final client = MockClient(
      (request) async => throw http.ClientException('offline'),
    );
    expect(
      await BackendReachabilityService.isBackendReachable(client: client),
      isFalse,
    );
  });
}
