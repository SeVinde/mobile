import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../models/models.dart';
import '../providers/core_providers.dart';
import 'token_store.dart';

/// Operațiile `/auth/*`.
class AuthRepository {
  AuthRepository(this.api, this.tokens);

  final ApiClient api;
  final TokenStore tokens;

  Future<User> _session(Object? raw) async {
    final j = asJson(raw);
    final access = asString(j['access_token']);
    final refresh = asString(j['refresh_token']);
    if (access.isNotEmpty) {
      await tokens.write(AuthTokens(accessToken: access, refreshToken: refresh));
    }
    return User.fromJson(asJson(j['user']));
  }

  Future<User> login({required String email, required String password}) async =>
      _session(await api.post('/auth/login', data: {'email': email.trim().toLowerCase(), 'password': password}));

  Future<User> register({required String name, required String email, required String password, String? phone}) async =>
      _session(await api.post('/auth/register', data: {
        'name': name.trim(),
        'email': email.trim().toLowerCase(),
        'password': password,
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      }));

  Future<void> logout() async {
    final t = await tokens.read();
    try {
      if (t != null) await api.post('/auth/logout', data: {'refresh_token': t.refreshToken});
    } catch (_) {
      // Deconectarea locală are loc oricum.
    }
    await tokens.clear();
  }

  Future<bool> hasSession() async => (await tokens.read()) != null;

  Future<User> me() async => User.fromJson(asJson(await api.get('/auth/me')));

  Future<User> updateMe(Map<String, dynamic> fields) async => User.fromJson(asJson(await api.patch('/auth/me', data: fields)));

  Future<String> uploadAvatar(String path) async {
    final res = asJson(await api.upload('/auth/me/avatar', field: 'file', files: [UploadFile(path: path)]));
    return asString(res['avatar_url']);
  }

  /// Backend-ul revocă toate refresh token-urile și întoarce o pereche nouă
  /// pentru sesiunea curentă – o salvăm, altfel următorul refresh ar delogă userul.
  Future<void> changePassword({required String current, required String next}) async {
    final j = asJson(await api.post('/auth/change-password', data: {'current_password': current, 'new_password': next}));
    final access = asString(j['access_token']);
    if (access.isNotEmpty) {
      await tokens.write(AuthTokens(accessToken: access, refreshToken: asString(j['refresh_token'])));
    }
  }

  /// `POST /auth/verify-email {code}` → `{email_verified, user}` (422 `fields.code`).
  Future<User?> verifyEmail(String code) async {
    final j = asJson(await api.post('/auth/verify-email', data: {'code': code.trim()}));
    return j['user'] is Map ? User.fromJson(asJson(j['user'])) : null;
  }

  /// `POST /auth/resend-verification` (429 dacă s-a cerut prea des).
  Future<void> resendVerification() => api.post('/auth/resend-verification');

  Future<void> forgotPassword(String email) => api.post('/auth/forgot-password', data: {'email': email.trim().toLowerCase()});

  Future<void> resetPassword({required String token, required String password}) =>
      api.post('/auth/reset-password', data: {'token': token.trim(), 'new_password': password});
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(apiClientProvider), ref.watch(tokenStoreProvider)),
);
