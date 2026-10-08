import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/app/theme.dart';
import 'package:sevinde/app/tokens.dart';
import 'package:sevinde/core/api/api_client.dart';
import 'package:sevinde/core/auth/token_store.dart';
import 'package:sevinde/core/providers/core_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef FakeHandler = Future<dynamic> Function(String method, String path, Object? body);

/// Client API fals: înregistrează apelurile și răspunde prin [handler].
class FakeApiClient extends ApiClient {
  FakeApiClient({this.handler, TokenStore? tokens}) : super(baseUrl: 'http://fake.test/api/v1', tokens: tokens ?? MemoryTokenStore());

  FakeHandler? handler;
  final calls = <({String method, String path, Object? body})>[];

  Future<dynamic> _h(String method, String path, Object? body) async {
    calls.add((method: method, path: path, body: body));
    if (handler == null) return <String, dynamic>{};
    return handler!(method, path, body);
  }

  @override
  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _h('GET', path, query);

  @override
  Future<dynamic> post(String path, {Object? data, Map<String, dynamic>? query}) => _h('POST', path, data);

  @override
  Future<dynamic> put(String path, {Object? data}) => _h('PUT', path, data);

  @override
  Future<dynamic> patch(String path, {Object? data}) => _h('PATCH', path, data);

  @override
  Future<dynamic> delete(String path, {Map<String, dynamic>? query}) => _h('DELETE', path, query);

  @override
  Future<dynamic> upload(String path, {required String field, required List<UploadFile> files}) => _h('UPLOAD', path, files);
}

/// Montează un widget cu temă + ProviderScope (fără google_fonts, fără rețea).
Future<ProviderContainer> pumpApp(
  WidgetTester tester,
  Widget child, {
  required FakeApiClient api,
  TokenStore? tokens,
  Map<String, Object> prefs = const {},
  bool dark = false,
}) async {
  useGoogleFonts = false;
  SharedPreferences.setMockInitialValues(prefs);
  final sp = await SharedPreferences.getInstance();
  final container = ProviderContainer(
    overrides: [
      sharedPrefsProvider.overrideWithValue(sp),
      tokenStoreProvider.overrideWithValue(tokens ?? api.tokens),
      apiClientProvider.overrideWithValue(api),
    ],
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildTheme(dark ? AppTokens.dark : AppTokens.light),
        home: child,
      ),
    ),
  );
  return container;
}

/// Dimensiunea de referință a designului (390 × 844).
Future<void> setPhoneSize(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
