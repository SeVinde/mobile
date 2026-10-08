/// Eroare uniformă a API-ului: `{"error": {"code", "message", "fields"}}`.
class ApiException implements Exception {
  const ApiException({
    required this.code,
    required this.message,
    this.fields = const {},
    this.statusCode,
  });

  /// `validation_error`, `unauthorized`, `forbidden`, `not_found`, `conflict`,
  /// `captcha_failed`, `rate_limited`, `blocked`, `internal` sau `network` (client).
  final String code;
  final String message;
  final Map<String, String> fields;
  final int? statusCode;

  bool get isUnauthorized => code == 'unauthorized' || statusCode == 401;
  bool get isNetwork => code == 'network';
  bool get isNotFound => code == 'not_found' || statusCode == 404;

  /// Mesaj/ofertă către (sau de la) un utilizator blocat – 403 `blocked`.
  bool get isBlocked => code == 'blocked';

  /// Mesajul pentru un câmp (`fields.title`), dacă există.
  String? field(String name) => fields[name];

  /// Construiește excepția din corpul unui răspuns de eroare.
  factory ApiException.fromResponse(Object? data, int? statusCode) {
    if (data is Map && data['error'] is Map) {
      final err = data['error'] as Map;
      final rawFields = err['fields'];
      final fields = <String, String>{};
      if (rawFields is Map) {
        rawFields.forEach((k, v) => fields['$k'] = '$v');
      }
      return ApiException(
        code: (err['code'] ?? _codeForStatus(statusCode)).toString(),
        message: (err['message'] ?? _messageForStatus(statusCode)).toString(),
        fields: fields,
        statusCode: statusCode,
      );
    }
    return ApiException(
      code: _codeForStatus(statusCode),
      message: _messageForStatus(statusCode),
      statusCode: statusCode,
    );
  }

  static const network = ApiException(
    code: 'network',
    message: 'Nu se poate contacta serverul. Verifică conexiunea la internet.',
  );

  static String _codeForStatus(int? s) => switch (s) {
        400 => 'bad_request',
        401 => 'unauthorized',
        403 => 'forbidden',
        404 => 'not_found',
        409 => 'conflict',
        422 => 'validation_error',
        429 => 'rate_limited',
        _ => 'internal',
      };

  static String _messageForStatus(int? s) => switch (s) {
        401 => 'Sesiunea a expirat. Autentifică-te din nou.',
        403 => 'Nu ai permisiunea pentru această acțiune.',
        404 => 'Nu am găsit ce căutai.',
        409 => 'Conflict cu datele existente.',
        422 => 'Date invalide. Verifică câmpurile.',
        429 => 'Prea multe încercări. Mai încearcă peste un minut.',
        _ => 'A apărut o eroare neașteptată. Încearcă din nou.',
      };

  @override
  String toString() => 'ApiException($code, $statusCode): $message';
}

/// Mesaj afișabil pentru orice eroare.
String errorMessage(Object error) {
  if (error is ApiException) return error.message;
  return 'A apărut o eroare neașteptată. Încearcă din nou.';
}
