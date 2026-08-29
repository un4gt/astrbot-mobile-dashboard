/// Single Dio instance configured with the user-saved server base URL,
/// auth bearer token, and AstrBot's `{status, message, data}` envelope
/// unwrap. Mirrors `dashboard/src/main.ts` axios setup.
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/secure_storage.dart';
import '../../shared/providers/app_providers.dart';
import 'api_exception.dart';
import 'local_debug_mock.dart';

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._storage);
  final SecureStorage _storage;

  @override
  Future<void> onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    // Skip /api/auth/login -- no token yet.
    if (!options.path.contains('/api/auth/login')) {
      final token = await _storage.readToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }
}

/// Key under which the envelope's success `message` is exposed in
/// `Response.extra`.
class EnvelopeInterceptorKeys {
  static const messageKey = 'envelope_message';
}

/// Ends the session when the server answers 401 outside /api/auth/login:
/// clears the saved token (which makes the GoRouter redirect drop the user
/// on /login) and flags `sessionExpiredProvider` so the login screen can say
/// why. Mirrors the axios response interceptor in `dashboard/src/main.ts`.
class _UnauthorizedInterceptor extends Interceptor {
  _UnauthorizedInterceptor(this._ref);
  final Ref _ref;

  /// Dashboard screens fire several requests at once; only the first 401
  /// should trigger the logout. Re-armed by any successful response, so the
  /// next expiry (after a fresh login) is handled too.
  bool _signaled = false;

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    _signaled = false;
    handler.next(response);
  }

  @override
  Future<void> onError(
      DioException err, ErrorInterceptorHandler handler) async {
    // Wrong credentials on the login endpoint also answer 401 -- that is a
    // form error for LoginScreen, not a session expiry.
    final isLogin = err.requestOptions.path.contains('/api/auth/login');
    if (err.response?.statusCode == 401 && !isLogin && !_signaled) {
      _signaled = true;
      await _ref.read(tokenProvider.notifier).clear();
      _ref.read(sessionExpiredProvider.notifier).mark();
    }
    handler.next(err);
  }
}

/// Unwraps the AstrBot envelope so call-sites can use `response.data`
/// directly as the inner payload. Throws ApiException on `status == 'error'`.
///
/// Success envelopes may still carry a meaningful `message` (e.g. the
/// plugin list reports load-failed plugins there) -- it is preserved in
/// `response.extra['envelope_message']` for call-sites that care.
class _EnvelopeInterceptor extends Interceptor {
  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final body = response.data;
    if (body is Map) {
      final status = body['status'];
      if (status == 'error') {
        final msg = body['message']?.toString() ?? 'Unknown server error';
        handler.reject(
          DioException(
            requestOptions: response.requestOptions,
            response: response,
            type: DioExceptionType.badResponse,
            error: ApiException(
              kind: ApiErrorKind.server,
              message: msg,
              statusCode: response.statusCode,
            ),
          ),
        );
        return;
      }
      if (status == 'ok') {
        final msg = body['message']?.toString();
        if (msg != null && msg.isNotEmpty) {
          response.extra[EnvelopeInterceptorKeys.messageKey] = msg;
        }
      }
      if (status == 'ok' && body.containsKey('data')) {
        response.data = body['data'];
      }
    }
    handler.next(response);
  }
}

/// Provider that rebuilds whenever the saved base URL changes so the dio
/// instance always points at the right server. In local debug mode the mock
/// interceptor is installed first and no request ever reaches the network.
final apiClientProvider = Provider<Dio>((ref) {
  final base = ref.watch(baseUrlProvider) ?? '';
  final localDebug = ref.watch(localDebugProvider);
  final dio = Dio(BaseOptions(
    baseUrl: base,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 30),
    headers: {'Accept': 'application/json'},
  ));
  if (localDebug) {
    dio.interceptors.add(LocalDebugInterceptor());
  }
  dio.interceptors
    ..add(_AuthInterceptor(ref.read(secureStorageProvider)))
    ..add(_EnvelopeInterceptor())
    ..add(_UnauthorizedInterceptor(ref));
  ref.onDispose(dio.close);
  return dio;
});
