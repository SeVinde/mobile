import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Perechea de tokenuri JWT (acces) + refresh.
class AuthTokens {
  const AuthTokens({required this.accessToken, required this.refreshToken});
  final String accessToken;
  final String refreshToken;
}

/// Stocarea tokenurilor. Implementarea de producție folosește
/// `flutter_secure_storage`; testele folosesc [MemoryTokenStore].
abstract class TokenStore {
  Future<AuthTokens?> read();
  Future<void> write(AuthTokens tokens);
  Future<void> clear();
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  static const _a = 'sv_access_token';
  static const _r = 'sv_refresh_token';

  AuthTokens? _cache;
  bool _loaded = false;

  @override
  Future<AuthTokens?> read() async {
    if (_loaded) return _cache;
    try {
      final a = await _s.read(key: _a);
      final r = await _s.read(key: _r);
      _cache = (a != null && r != null) ? AuthTokens(accessToken: a, refreshToken: r) : null;
    } catch (_) {
      _cache = null;
    }
    _loaded = true;
    return _cache;
  }

  @override
  Future<void> write(AuthTokens tokens) async {
    _cache = tokens;
    _loaded = true;
    await _s.write(key: _a, value: tokens.accessToken);
    await _s.write(key: _r, value: tokens.refreshToken);
  }

  @override
  Future<void> clear() async {
    _cache = null;
    _loaded = true;
    await _s.delete(key: _a);
    await _s.delete(key: _r);
  }
}

class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this._tokens]);
  AuthTokens? _tokens;

  @override
  Future<AuthTokens?> read() async => _tokens;

  @override
  Future<void> write(AuthTokens tokens) async => _tokens = tokens;

  @override
  Future<void> clear() async => _tokens = null;
}
