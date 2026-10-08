import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_exception.dart';
import '../models/models.dart';
import '../providers/core_providers.dart';
import 'auth_repository.dart';

/// Starea sesiunii. `user == null` → vizitator.
class AuthState {
  const AuthState({this.user});
  final User? user;
  bool get isLoggedIn => user != null;
}

/// Sesiunea utilizatorului. Profilul e păstrat în `shared_preferences`
/// (pornire instantanee), tokenurile în secure storage. La pornire profilul
/// se revalidează cu `GET /auth/me`.
class AuthController extends Notifier<AuthState> {
  static const _userKey = 'auth_user';

  @override
  AuthState build() {
    final api = ref.read(apiClientProvider);
    api.onSessionExpired = _expire;
    final raw = ref.read(sharedPrefsProvider).getString(_userKey);
    User? cached;
    if (raw != null) {
      try {
        cached = User.fromJson(asJson(jsonDecode(raw)));
      } catch (_) {
        cached = null;
      }
    }
    if (cached != null) Future.microtask(refreshMe);
    return AuthState(user: cached);
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);

  Future<void> _persist(User? u) async {
    final prefs = ref.read(sharedPrefsProvider);
    if (u == null) {
      await prefs.remove(_userKey);
    } else {
      await prefs.setString(_userKey, jsonEncode(u.toJson()));
    }
  }

  void _set(User? u) {
    state = AuthState(user: u);
    _persist(u);
  }

  void _expire() {
    if (state.user != null) _set(null);
  }

  Future<User> login(String email, String password) async {
    final u = await _repo.login(email: email, password: password);
    _set(u);
    return u;
  }

  Future<User> register({required String name, required String email, required String password, String? phone}) async {
    final u = await _repo.register(name: name, email: email, password: password, phone: phone);
    _set(u);
    return u;
  }

  /// Revalidează profilul; la 401 definitiv golește sesiunea.
  Future<void> refreshMe() async {
    try {
      if (!await _repo.hasSession()) {
        _set(null);
        return;
      }
      _set(await _repo.me());
    } on ApiException catch (e) {
      if (e.isUnauthorized) _set(null);
    } catch (_) {}
  }

  void updateUser(User u) => _set(u);

  Future<void> logout() async {
    await _repo.logout();
    _set(null);
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Id-ul utilizatorului curent (sau null).
final currentUserIdProvider = Provider<int?>((ref) => ref.watch(authControllerProvider.select((s) => s.user?.id)));
