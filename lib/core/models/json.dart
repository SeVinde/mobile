/// Helper-e tolerante pentru parsarea JSON-ului din API.
typedef Json = Map<String, dynamic>;

Json asJson(Object? v) => v is Map ? v.map((k, val) => MapEntry('$k', val)) : <String, dynamic>{};

int asInt(Object? v, [int fallback = 0]) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? double.tryParse(v)?.toInt() ?? fallback;
  return fallback;
}

int? asIntOrNull(Object? v) => v == null ? null : asInt(v);

double asDouble(Object? v, [double fallback = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '.')) ?? fallback;
  return fallback;
}

double? asDoubleOrNull(Object? v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v.replaceAll(',', '.'));
  return null;
}

String asString(Object? v, [String fallback = '']) => v == null ? fallback : v.toString();

String? asStringOrNull(Object? v) {
  if (v == null) return null;
  final s = v.toString();
  return s.isEmpty ? null : s;
}

bool asBool(Object? v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) return v == 'true' || v == '1';
  return fallback;
}

DateTime? asDate(Object? v) {
  if (v == null) return null;
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v)?.toLocal();
  return null;
}

List<T> asList<T>(Object? v, T Function(Json) f) =>
    v is List ? v.whereType<Map>().map((e) => f(asJson(e))).toList() : <T>[];

/// Răspuns paginat: `{items, total, page, per_page}`.
class PageResult<T> {
  const PageResult({required this.items, required this.total, required this.page, required this.perPage});

  final List<T> items;
  final int total;
  final int page;
  final int perPage;

  bool get hasMore => page * perPage < total && items.isNotEmpty;

  factory PageResult.fromJson(Object? raw, T Function(Json) f) {
    final j = asJson(raw);
    final items = asList(j['items'], f);
    return PageResult(
      items: items,
      total: asInt(j['total'], items.length),
      page: asInt(j['page'], 1),
      perPage: asInt(j['per_page'], items.isEmpty ? 20 : items.length),
    );
  }
}
