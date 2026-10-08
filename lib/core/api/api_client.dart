import 'dart:async';

import 'package:dio/dio.dart';

import '../auth/token_store.dart';
import 'api_exception.dart';

/// Un fișier pentru upload multipart.
class UploadFile {
  const UploadFile({required this.path, this.filename, this.bytes});
  final String path;
  final String? filename;
  final List<int>? bytes;
}

/// Client HTTP peste Dio pentru `/api/v1`.
///
/// - adaugă `Authorization: Bearer <access_token>`;
/// - la 401 încearcă o singură dată `POST /auth/refresh` (rotire tokenuri) și
///   reia cererea; dacă refresh-ul eșuează, golește sesiunea ([onSessionExpired]);
/// - convertește orice eroare în [ApiException].
///
/// Toate metodele publice sunt virtuale, ca testele să poată folosi un fals.
class ApiClient {
  ApiClient({required String baseUrl, required this.tokens, Dio? dio})
      : dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 25),
              sendTimeout: const Duration(seconds: 60),
              headers: {'Accept': 'application/json'},
            )) {
    this.dio.interceptors.add(InterceptorsWrapper(
          onRequest: _onRequest,
          onError: _onError,
        ));
  }

  final Dio dio;
  final TokenStore tokens;

  /// Apelat când tokenul de refresh nu mai e valid (utilizator delogat).
  void Function()? onSessionExpired;

  /// Apelat după o rotire reușită a tokenurilor.
  void Function(AuthTokens tokens)? onTokensRefreshed;

  Future<AuthTokens?>? _refreshing;

  static const _noAuthPaths = ['/auth/login', '/auth/register', '/auth/refresh', '/auth/forgot-password', '/auth/reset-password'];

  Future<void> _onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (!_noAuthPaths.contains(options.path) && options.headers['Authorization'] == null) {
      final t = await tokens.read();
      if (t != null) options.headers['Authorization'] = 'Bearer ${t.accessToken}';
    }
    handler.next(options);
  }

  Future<void> _onError(DioException err, ErrorInterceptorHandler handler) async {
    final req = err.requestOptions;
    final is401 = err.response?.statusCode == 401;
    if (!is401 || _noAuthPaths.contains(req.path) || req.extra['retried'] == true) {
      return handler.next(err);
    }
    final current = await tokens.read();
    if (current == null) return handler.next(err);

    final fresh = await _refresh(current);
    if (fresh == null) return handler.next(err);
    try {
      final opts = req.copyWith(
        headers: {...req.headers, 'Authorization': 'Bearer ${fresh.accessToken}'},
        extra: {...req.extra, 'retried': true},
      );
      final res = await dio.fetch<dynamic>(opts);
      handler.resolve(res);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  /// Rotește tokenurile; cererile concurente așteaptă același refresh.
  Future<AuthTokens?> _refresh(AuthTokens current) {
    return _refreshing ??= () async {
      try {
        final plain = Dio(BaseOptions(baseUrl: dio.options.baseUrl, connectTimeout: dio.options.connectTimeout));
        final res = await plain.post<dynamic>('/auth/refresh', data: {'refresh_token': current.refreshToken});
        final data = res.data;
        if (data is Map && data['access_token'] != null) {
          final t = AuthTokens(
            accessToken: data['access_token'].toString(),
            refreshToken: (data['refresh_token'] ?? current.refreshToken).toString(),
          );
          await tokens.write(t);
          onTokensRefreshed?.call(t);
          return t;
        }
      } on DioException catch (e) {
        final code = e.response?.statusCode;
        if (code == null) return null; // eroare de rețea: păstrăm sesiunea
      } catch (_) {}
      await tokens.clear();
      onSessionExpired?.call();
      return null;
    }()
        .whenComplete(() => _refreshing = null);
  }

  // ---------------------------------------------------------------- requests

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.get<dynamic>(path, queryParameters: _clean(query)));

  Future<dynamic> post(String path, {Object? data, Map<String, dynamic>? query}) =>
      _send(() => dio.post<dynamic>(path, data: data ?? const <String, dynamic>{}, queryParameters: _clean(query)));

  Future<dynamic> put(String path, {Object? data}) =>
      _send(() => dio.put<dynamic>(path, data: data ?? const <String, dynamic>{}));

  Future<dynamic> patch(String path, {Object? data}) =>
      _send(() => dio.patch<dynamic>(path, data: data ?? const <String, dynamic>{}));

  Future<dynamic> delete(String path, {Map<String, dynamic>? query}) =>
      _send(() => dio.delete<dynamic>(path, queryParameters: _clean(query)));

  /// Upload multipart (`files[]` pentru imagini anunț, `file` pentru avatar).
  Future<dynamic> upload(String path, {required String field, required List<UploadFile> files}) async {
    final form = FormData();
    for (final f in files) {
      final name = f.filename ?? f.path.split('/').last;
      final mf = f.bytes != null
          ? MultipartFile.fromBytes(f.bytes!, filename: name, contentType: _mime(name))
          : await MultipartFile.fromFile(f.path, filename: name, contentType: _mime(name));
      form.files.add(MapEntry(field, mf));
    }
    return _send(() => dio.post<dynamic>(path, data: form));
  }

  static DioMediaType _mime(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.png')) return DioMediaType('image', 'png');
    if (n.endsWith('.webp')) return DioMediaType('image', 'webp');
    return DioMediaType('image', 'jpeg');
  }

  static Map<String, dynamic>? _clean(Map<String, dynamic>? q) {
    if (q == null) return null;
    final out = <String, dynamic>{};
    q.forEach((k, v) {
      if (v == null) return;
      if (v is String && v.isEmpty) return;
      out[k] = v is bool ? (v ? 'true' : 'false') : v;
    });
    return out;
  }

  Future<dynamic> _send(Future<Response<dynamic>> Function() run) async {
    try {
      final res = await run();
      return res.data;
    } on DioException catch (e) {
      throw mapDioError(e);
    }
  }

  /// Mapare `DioException` → [ApiException].
  static ApiException mapDioError(DioException e) {
    final res = e.response;
    if (res == null) {
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.sendTimeout:
          return const ApiException(code: 'network', message: 'Serverul răspunde prea greu. Încearcă din nou.');
        default:
          return ApiException.network;
      }
    }
    return ApiException.fromResponse(res.data, res.statusCode);
  }
}
