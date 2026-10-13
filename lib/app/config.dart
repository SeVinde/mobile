/// Configurația aplicației, injectată la build cu `--dart-define`.
///
/// Exemple:
///   flutter run --dart-define=API_BASE_URL=http://localhost:8080
///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080   (emulator Android)
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:8080',
);

/// Prefixul REST al API-ului.
const apiPrefix = '/api/v1';

/// URL complet al API-ului REST.
String get apiRoot => '$apiBaseUrl$apiPrefix';

/// Pagina HTML cu widgetul reCAPTCHA (servită de backend).
String get captchaPageUrl => '$apiRoot/captcha';

/// Șablon tile-uri OpenStreetMap.
const osmTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Pachetul aplicației, trimis ca User-Agent la serverele de tile-uri.
const appPackageName = 'ro.sevinde.sevinde';

/// Ruta de pornire (QA / capturi de ecran), ex. `--dart-define=INITIAL_ROUTE=/listing/3`.
const initialRoute = String.fromEnvironment('INITIAL_ROUTE', defaultValue: '/');
