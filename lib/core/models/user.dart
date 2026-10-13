import 'json.dart';

class UserStats {
  const UserStats({
    this.activeListings = 0,
    this.sold = 0,
    this.rating = 0,
    this.reviewsCount = 0,
    this.responseTimeLabel,
  });

  final int activeListings;
  final int sold;
  final double rating;
  final int reviewsCount;
  final String? responseTimeLabel;

  factory UserStats.fromJson(Json j) => UserStats(
        activeListings: asInt(j['active_listings']),
        sold: asInt(j['sold']),
        rating: asDouble(j['rating']),
        reviewsCount: asInt(j['reviews_count']),
        responseTimeLabel: asStringOrNull(j['response_time_label']),
      );

  Json toJson() => {
        'active_listings': activeListings,
        'sold': sold,
        'rating': rating,
        'reviews_count': reviewsCount,
        'response_time_label': responseTimeLabel,
      };
}

/// `User` public (+ câmpurile private când vine din `/auth/me`).
class User {
  const User({
    required this.id,
    required this.name,
    this.avatarUrl,
    this.city,
    this.createdAt,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.stats = const UserStats(),
    this.email,
    this.phone,
    this.role,
    this.status,
    this.bio,
    this.lat,
    this.lng,
    this.lastLoginAt,
  });

  final int id;
  final String name;
  final String? avatarUrl;
  final String? city;
  final DateTime? createdAt;
  final bool emailVerified;
  final bool phoneVerified;
  final UserStats stats;

  // UserPrivate
  final String? email;
  final String? phone;
  final String? role;
  final String? status;
  final String? bio;
  final double? lat;
  final double? lng;
  final DateTime? lastLoginAt;

  bool get isAdmin => role == 'admin';

  factory User.fromJson(Json j) => User(
        id: asInt(j['id']),
        name: asString(j['name'], 'Utilizator'),
        avatarUrl: asStringOrNull(j['avatar_url']),
        city: asStringOrNull(j['city']),
        createdAt: asDate(j['created_at']),
        emailVerified: asBool(j['email_verified']),
        phoneVerified: asBool(j['phone_verified']),
        stats: UserStats.fromJson(asJson(j['stats'])),
        email: asStringOrNull(j['email']),
        phone: asStringOrNull(j['phone']),
        role: asStringOrNull(j['role']),
        status: asStringOrNull(j['status']),
        bio: asStringOrNull(j['bio']),
        lat: asDoubleOrNull(j['lat']),
        lng: asDoubleOrNull(j['lng']),
        lastLoginAt: asDate(j['last_login_at']),
      );

  Json toJson() => {
        'id': id,
        'name': name,
        'avatar_url': avatarUrl,
        'city': city,
        'created_at': createdAt?.toUtc().toIso8601String(),
        'email_verified': emailVerified,
        'phone_verified': phoneVerified,
        'stats': stats.toJson(),
        'email': email,
        'phone': phone,
        'role': role,
        'status': status,
        'bio': bio,
        'lat': lat,
        'lng': lng,
        'last_login_at': lastLoginAt?.toUtc().toIso8601String(),
      };
}
