import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:investment_assistant/api/client.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all Dio clients clear expired auth once for 401 responses', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'expired-token',
      'user_data': '{"id":"user-1"}',
    });
    final preferences = await SharedPreferences.getInstance();
    final client = GLMApiClient.instance;
    final clients = <String, Dio>{
      'dio': client.dio,
      'aiDio': client.aiDio,
      'chartDio': client.chartDio,
    };
    final adapters = <String, _UnauthorizedAdapter>{};
    var notifications = 0;
    client.onUnauthorized = () => notifications++;

    for (final entry in clients.entries) {
      final adapter = _UnauthorizedAdapter();
      adapters[entry.key] = adapter;
      entry.value.httpClientAdapter = adapter;
      entry.value.options.validateStatus = entry.key == 'dio'
          ? (status) => status == 401
          : (status) => status != null && status >= 200 && status < 400;
    }

    for (final entry in clients.entries) {
      final token = 'expired-${entry.key}';
      await preferences.setString('auth_token', token);
      await preferences.setString('user_data', '{"id":"user-1"}');
      client.setAuthToken(token);
      notifications = 0;

      await _requestAndIgnoreUnauthorized(entry.value);

      expect(notifications, 1, reason: '${entry.key} should notify once');
      expect(preferences.getString('auth_token'), isNull);
      expect(preferences.getString('user_data'), isNull);
      expect(adapters[entry.key]!.requests.last.headers['Authorization'],
          'Bearer $token');
    }

    const concurrentToken = 'expired-concurrent-token';
    await preferences.setString('auth_token', concurrentToken);
    await preferences.setString('user_data', '{"id":"user-1"}');
    client.setAuthToken(concurrentToken);
    notifications = 0;

    await Future.wait(clients.values.map(_requestAndIgnoreUnauthorized));

    expect(notifications, 1);
    expect(preferences.getString('auth_token'), isNull);
    expect(preferences.getString('user_data'), isNull);
    for (final adapter in adapters.values) {
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests.last.headers['Authorization'],
          'Bearer $concurrentToken');
    }

    client.onUnauthorized = null;
  });
}

Future<void> _requestAndIgnoreUnauthorized(Dio dio) async {
  try {
    await dio.get('/unauthorized');
  } on DioException {
    return;
  }
}

class _UnauthorizedAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      'unauthorized',
      401,
      headers: {
        Headers.contentTypeHeader: ['text/plain']
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
