import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../format/format.dart';
import '../models/models.dart';
import '../providers/core_providers.dart';

/// Orașul și raza selectate pe Acasă (persistate).
class LocationPref {
  const LocationPref({this.city, this.lat, this.lng, this.radiusKm});

  /// `null` → toată țara.
  final String? city;
  final double? lat;
  final double? lng;
  final double? radiusKm;

  bool get isNationwide => city == null || lat == null || lng == null;

  static const fallback = LocationPref(city: 'Cluj-Napoca', lat: 46.7712, lng: 23.6236, radiusKm: 5);
  static const nationwide = LocationPref();

  /// `Cluj-Napoca · 5 km` / `Toată țara`
  String get label {
    if (isNationwide) return 'Toată țara';
    if (radiusKm == null) return city!;
    return '$city · ${fmtNumber(radiusKm!)} km';
  }

  /// `CLUJ-NAPOCA, 5 KM` / `TOATĂ ȚARA`
  String get upperLabel {
    if (isNationwide) return 'TOATĂ ȚARA';
    if (radiusKm == null) return city!.toUpperCase();
    return '${city!.toUpperCase()}, ${fmtNumber(radiusKm!)} KM';
  }

  Json toJson() => {'city': city, 'lat': lat, 'lng': lng, 'radius_km': radiusKm};

  factory LocationPref.fromJson(Json j) => LocationPref(
        city: asStringOrNull(j['city']),
        lat: asDoubleOrNull(j['lat']),
        lng: asDoubleOrNull(j['lng']),
        radiusKm: asDoubleOrNull(j['radius_km']),
      );
}

class LocationController extends Notifier<LocationPref> {
  static const _key = 'location_pref';

  @override
  LocationPref build() {
    final raw = ref.read(sharedPrefsProvider).getString(_key);
    if (raw == null) return LocationPref.fallback;
    try {
      return LocationPref.fromJson(asJson(jsonDecode(raw)));
    } catch (_) {
      return LocationPref.fallback;
    }
  }

  Future<void> set(LocationPref p) async {
    state = p;
    await ref.read(sharedPrefsProvider).setString(_key, jsonEncode(p.toJson()));
  }
}

final locationControllerProvider = NotifierProvider<LocationController, LocationPref>(LocationController.new);
