// Regression tests for the 401 session-expiry flow: a 401 outside the login
// endpoint must clear the saved token and raise `sessionExpiredProvider` (which
// is what routes the user back to /login), while a 401 ON the login endpoint
// (wrong credentials) must not.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:astrbot_mobile/core/api/api_client.dart';
import 'package:astrbot_mobile/core/storage/prefs.dart';
import 'package:astrbot_mobile/core/storage/secure_storage.dart';
import 'package:astrbot_mobile/shared/providers/app_providers.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  test('401 outside login clears token and marks session expired', () async {
    final secure = _FakeSecure()..writeTokenSync('stale-token');
    final (container, dio) = await _wire(secure, (_) => _json(401, {
          'status': 'error',
          'message': 'Unauthorized',
        }));
    addTearDown(container.dispose);

    expect(container.read(tokenProvider).valueOrNull, 'stale-token');

    await expectLater(
      dio.get<dynamic>('/api/stat/get'),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );

    // Token gone from both the provider and the underlying storage, and the
    // login screen has been told why.
    expect(container.read(tokenProvider).valueOrNull, isNull);
    expect(await secure.readToken(), isNull);
    expect(container.read(sessionExpiredProvider), isTrue);
  });

  test('401 on the login endpoint is a form error, not a logout', () async {
    final secure = _FakeSecure()..writeTokenSync('existing-token');
    final (container, dio) = await _wire(
        secure,
        (options) => options.path.contains('/api/auth/login')
            ? _json(401, {'status': 'error', 'message': '用户名或密码错误'})
            : _json(200, {'status': 'ok', 'data': {}}));
    addTearDown(container.dispose);

    await expectLater(
      dio.post<dynamic>('/api/auth/login', data: {}),
      throwsA(isA<DioException>()
          .having((e) => e.response?.statusCode, 'status', 401)),
    );

    expect(await secure.readToken(), 'existing-token');
    expect(container.read(sessionExpiredProvider), isFalse);
  });

  test('expiry handling re-arms after a successful login', () async {
    final secure = _FakeSecure()..writeTokenSync('t1');
    final (container, dio) = await _wire(
        secure,
        (options) => options.path.contains('/api/auth/login')
            ? _json(200, {
                'status': 'ok',
                'data': {'token': 't2', 'username': 'astrbot'}
              })
            : _json(401, {'status': 'error', 'message': 'Unauthorized'}));
    addTearDown(container.dispose);

    // 1) Session expires while browsing.
    await expectLater(dio.get<dynamic>('/api/stat/get'), throwsA(anything));
    expect(await secure.readToken(), isNull);
    expect(container.read(sessionExpiredProvider), isTrue);

    // 2) User signs in again on the login screen.
    await dio.post<dynamic>('/api/auth/login', data: {});
    await container.read(tokenProvider.notifier).set('t2');
    container.read(sessionExpiredProvider.notifier).consume();

    // 3) The next expiry must fire the logout again, not be swallowed by the
    //    earlier one-shot guard.
    await expectLater(dio.get<dynamic>('/api/stat/get'), throwsA(anything));
    expect(await secure.readToken(), isNull);
    expect(container.read(sessionExpiredProvider), isTrue);
  });
}

/// Builds a ProviderContainer wired with fake prefs/storage and the real
/// `apiClientProvider` dio, whose network layer is replaced by [respond].
Future<(ProviderContainer, Dio)> _wire(
  _FakeSecure secure,
  ResponseBody Function(RequestOptions) respond,
) async {
  final prefs = Prefs(await SharedPreferences.getInstance());
  await prefs.setBaseUrl('http://server.test');
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    secureStorageProvider.overrideWithValue(secure),
  ]);
  final dio = container.read(apiClientProvider);
  dio.httpClientAdapter = _FakeAdapter(respond);
  // Force tokenProvider to load from storage before the requests run.
  await container.read(tokenProvider.future);
  return (container, dio);
}

ResponseBody _json(int status, Map<String, dynamic> body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.respond);
  final ResponseBody Function(RequestOptions options) respond;

  @override
  Future<ResponseBody> fetch(RequestOptions options,
          Stream<Uint8List>? requestStream, Future? cancelFuture) async =>
      respond(options);

  @override
  void close({bool force = true}) {}
}

class _FakeSecure implements SecureStorage {
  final Map<String, String> _map = {};

  @override
  Future<String?> readToken() async => _map['astrbot.token'];
  @override
  Future<void> writeToken(String t) async => _map['astrbot.token'] = t;
  void writeTokenSync(String t) => _map['astrbot.token'] = t;
  @override
  Future<void> clearToken() async => _map.remove('astrbot.token');
  @override
  Future<String?> read(String key) async => _map[key];
  @override
  Future<void> write(String key, String value) async => _map[key] = value;
  @override
  Future<void> delete(String key) async => _map.remove(key);
}
