import '../../../core/format/format.dart';
import '../../../core/location/location_controller.dart';
import '../../../core/models/models.dart';

/// Sortările disponibile (ciclul din design + extra din sheet).
const sortLabels = {
  'newest': 'Cele mai noi',
  'price_asc': 'Preț crescător',
  'nearest': 'Cele mai apropiate',
  'price_desc': 'Preț descrescător',
  'popular': 'Populare',
};

/// Ciclul butonului „Sortare” din design.
const sortCycle = ['newest', 'price_asc', 'nearest'];

/// Filtrele unei căutări (`GET /listings`).
class SearchFilters {
  const SearchFilters({
    this.q = '',
    this.categoryId,
    this.categoryName,
    this.minPrice,
    this.maxPrice,
    this.condition,
    this.acceptsOffers,
    this.city,
    this.lat,
    this.lng,
    this.radiusKm,
    this.sort = 'newest',
    this.userId,
  });

  final String q;
  final int? categoryId;
  final String? categoryName;
  final double? minPrice;
  final double? maxPrice;
  final String? condition;
  final bool? acceptsOffers;
  final String? city;
  final double? lat;
  final double? lng;
  final double? radiusKm;
  final String sort;
  final int? userId;

  bool get hasGeo => lat != null && lng != null;

  /// Numărul filtrelor active (pentru „Filtre · 2”).
  int get activeCount => [
        categoryId != null,
        minPrice != null,
        maxPrice != null,
        condition != null,
        acceptsOffers == true,
      ].where((b) => b).length;

  SearchFilters copyWith({
    String? q,
    int? Function()? categoryId,
    String? Function()? categoryName,
    double? Function()? minPrice,
    double? Function()? maxPrice,
    String? Function()? condition,
    bool? Function()? acceptsOffers,
    String? Function()? city,
    double? Function()? lat,
    double? Function()? lng,
    double? Function()? radiusKm,
    String? sort,
  }) =>
      SearchFilters(
        q: q ?? this.q,
        categoryId: categoryId != null ? categoryId() : this.categoryId,
        categoryName: categoryName != null ? categoryName() : this.categoryName,
        minPrice: minPrice != null ? minPrice() : this.minPrice,
        maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
        condition: condition != null ? condition() : this.condition,
        acceptsOffers: acceptsOffers != null ? acceptsOffers() : this.acceptsOffers,
        city: city != null ? city() : this.city,
        lat: lat != null ? lat() : this.lat,
        lng: lng != null ? lng() : this.lng,
        radiusKm: radiusKm != null ? radiusKm() : this.radiusKm,
        sort: sort ?? this.sort,
        userId: userId,
      );

  /// Aplică locația preferată (oraș + rază) dacă filtrele nu au una.
  SearchFilters withLocation(LocationPref p) {
    if (hasGeo || city != null) return this;
    if (p.isNationwide) return this;
    return copyWith(city: () => p.city, lat: () => p.lat, lng: () => p.lng, radiusKm: () => p.radiusKm);
  }

  /// Parametrii pentru `GET /listings`.
  Map<String, dynamic> toQuery() => {
        'q': q.trim(),
        'category_id': categoryId,
        'min_price': minPrice,
        'max_price': maxPrice,
        'condition': condition,
        'accepts_offers': acceptsOffers == true ? true : null,
        // Cu coordonate + rază căutăm geografic; fără rază, după numele orașului.
        'city': hasGeo && radiusKm != null ? null : city,
        'lat': lat,
        'lng': lng,
        'radius_km': hasGeo ? radiusKm : null,
        'sort': sort,
        'user_id': userId,
      };

  /// Corpul pentru `POST /saved-searches`.
  Map<String, dynamic> toSavedSearch() => {
        'query': q.trim(),
        'category_id': categoryId,
        'min_price': minPrice,
        'max_price': maxPrice,
        'condition': condition,
        'accepts_offers': acceptsOffers,
        'city': city,
        'lat': lat,
        'lng': lng,
        'radius_km': radiusKm,
        'alerts_enabled': true,
      }..removeWhere((k, v) => v == null || (v is String && v.isEmpty));

  /// Parametrii din URL-ul rutei `/results`.
  Map<String, String> toRouteParams() {
    final m = <String, String>{};
    void put(String k, Object? v) {
      if (v == null) return;
      final s = v is double ? (v == v.roundToDouble() ? v.round().toString() : v.toString()) : v.toString();
      if (s.isNotEmpty) m[k] = s;
    }

    put('q', q.trim());
    put('category_id', categoryId);
    put('category', categoryName);
    put('min_price', minPrice);
    put('max_price', maxPrice);
    put('condition', condition);
    if (acceptsOffers == true) put('accepts_offers', 'true');
    put('city', city);
    put('lat', lat);
    put('lng', lng);
    put('radius_km', radiusKm);
    if (sort != 'newest') put('sort', sort);
    return m;
  }

  factory SearchFilters.fromRouteParams(Map<String, String> p) => SearchFilters(
        q: p['q'] ?? '',
        categoryId: int.tryParse(p['category_id'] ?? ''),
        categoryName: p['category'],
        minPrice: double.tryParse(p['min_price'] ?? ''),
        maxPrice: double.tryParse(p['max_price'] ?? ''),
        condition: p['condition'],
        acceptsOffers: p['accepts_offers'] == 'true' ? true : null,
        city: p['city'],
        lat: double.tryParse(p['lat'] ?? ''),
        lng: double.tryParse(p['lng'] ?? ''),
        radiusKm: double.tryParse(p['radius_km'] ?? ''),
        sort: p['sort'] ?? 'newest',
      );

  factory SearchFilters.fromSaved(SavedSearch s) => SearchFilters(
        q: s.query,
        categoryId: s.categoryId,
        minPrice: s.minPrice,
        maxPrice: s.maxPrice,
        condition: s.condition,
        acceptsOffers: s.acceptsOffers,
        city: s.city,
        lat: s.lat,
        lng: s.lng,
        radiusKm: s.radiusKm,
      );

  /// `CLUJ-NAPOCA, 5 KM` / `TOATĂ ȚARA`.
  /// „Cluj-Napoca, 5 km” / „Toată țara”.
  String get locationLabel {
    if (city == null && !hasGeo) return 'Toată țara';
    final c = city ?? 'Zona selectată';
    return radiusKm == null ? c : '$c, ${fmtNumber(radiusKm!)} km';
  }

  String get locationUpper => locationLabel.toUpperCase();
}

/// Contorul din Rezultate: textul se construiește întreg („21 de rezultate ·
/// Cluj-Napoca, 5 km”) și abia apoi se trece cu majuscule, ca „de” inserat de
/// [plural] să nu rămână cu litere mici.
String resultsSummary(int total, SearchFilters f) =>
    '${plural(total, 'rezultat', 'rezultate')} · ${f.locationLabel}'.toUpperCase();
