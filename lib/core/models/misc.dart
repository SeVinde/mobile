import 'dart:convert';

import 'json.dart';
import 'listing.dart';
import 'user.dart';

class City {
  const City({required this.name, this.county = '', required this.lat, required this.lng});
  final String name;
  final String county;
  final double lat;
  final double lng;

  factory City.fromJson(Json j) => City(
        name: asString(j['name']),
        county: asString(j['county']),
        lat: asDouble(j['lat']),
        lng: asDouble(j['lng']),
      );
}

class SavedSearch {
  const SavedSearch({
    required this.id,
    this.query = '',
    this.categoryId,
    this.minPrice,
    this.maxPrice,
    this.condition,
    this.acceptsOffers,
    this.city,
    this.lat,
    this.lng,
    this.radiusKm,
    this.alertsEnabled = true,
    this.filtersLabel = '',
    this.newCount = 0,
  });

  final int id;
  final String query;
  final int? categoryId;
  final double? minPrice;
  final double? maxPrice;
  final String? condition;
  final bool? acceptsOffers;
  final String? city;
  final double? lat;
  final double? lng;
  final double? radiusKm;
  final bool alertsEnabled;
  final String filtersLabel;
  final int newCount;

  factory SavedSearch.fromJson(Json j) => SavedSearch(
        id: asInt(j['id']),
        query: asString(j['query']),
        categoryId: asIntOrNull(j['category_id']),
        minPrice: asDoubleOrNull(j['min_price']),
        maxPrice: asDoubleOrNull(j['max_price']),
        condition: asStringOrNull(j['condition']),
        acceptsOffers: j['accepts_offers'] == null ? null : asBool(j['accepts_offers']),
        city: asStringOrNull(j['city']),
        lat: asDoubleOrNull(j['lat']),
        lng: asDoubleOrNull(j['lng']),
        radiusKm: asDoubleOrNull(j['radius_km']),
        alertsEnabled: asBool(j['alerts_enabled'], true),
        filtersLabel: asString(j['filters_label']),
        newCount: asInt(j['new_count']),
      );

  SavedSearch copyWith({bool? alertsEnabled, int? newCount}) => SavedSearch(
        id: id,
        query: query,
        categoryId: categoryId,
        minPrice: minPrice,
        maxPrice: maxPrice,
        condition: condition,
        acceptsOffers: acceptsOffers,
        city: city,
        lat: lat,
        lng: lng,
        radiusKm: radiusKm,
        alertsEnabled: alertsEnabled ?? this.alertsEnabled,
        filtersLabel: filtersLabel,
        newCount: newCount ?? this.newCount,
      );
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    this.body = '',
    this.data = const {},
    this.readAt,
    this.createdAt,
  });

  final int id;

  /// `offer` | `message` | `saved_search` | `system` | `listing`
  final String type;
  final String title;
  final String body;
  final Json data;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isRead => readAt != null;

  factory AppNotification.fromJson(Json j) {
    Json data = {};
    final raw = j['data'];
    if (raw is Map) {
      data = asJson(raw);
    } else if (raw is String && raw.isNotEmpty) {
      data = _tryDecode(raw);
    }
    return AppNotification(
      id: asInt(j['id']),
      type: asString(j['type'], 'system'),
      title: asString(j['title']),
      body: asString(j['body']),
      data: data,
      readAt: asDate(j['read_at']),
      createdAt: asDate(j['created_at']),
    );
  }

  AppNotification markRead() => AppNotification(
        id: id,
        type: type,
        title: title,
        body: body,
        data: data,
        readAt: readAt ?? DateTime.now(),
        createdAt: createdAt,
      );
}

Json _tryDecode(String s) {
  try {
    return asJson(jsonDecode(s));
  } catch (_) {
    return {};
  }
}

class Review {
  const Review({
    required this.id,
    required this.rating,
    this.comment = '',
    this.reviewer,
    this.listingTitle,
    this.listingId,
    this.createdAt,
  });

  final int id;
  final int? listingId;
  final int rating;
  final String comment;
  final User? reviewer;
  final String? listingTitle;
  final DateTime? createdAt;

  factory Review.fromJson(Json j) => Review(
        id: asInt(j['id']),
        rating: asInt(j['rating']),
        comment: asString(j['comment']),
        reviewer: j['reviewer'] is Map ? User.fromJson(asJson(j['reviewer'])) : null,
        listingTitle: asStringOrNull(j['listing_title']),
        listingId: asIntOrNull(j['listing_id']),
        createdAt: asDate(j['created_at']),
      );
}

class ReviewsPage {
  const ReviewsPage({required this.items, this.average = 0, this.total = 0});
  final List<Review> items;
  final double average;
  final int total;

  factory ReviewsPage.fromJson(Object? raw) {
    final j = asJson(raw);
    final items = asList(j['items'], Review.fromJson);
    return ReviewsPage(items: items, average: asDouble(j['average']), total: asInt(j['total'], items.length));
  }
}

class Transaction {
  const Transaction({
    required this.id,
    required this.listing,
    required this.role,
    required this.amount,
    this.amountLabel,
    this.otherUser,
    this.createdAt,
  });

  final int id;
  final Listing listing;
  final String role;
  final double amount;
  final String? amountLabel;
  final User? otherUser;
  final DateTime? createdAt;

  factory Transaction.fromJson(Json j) => Transaction(
        id: asInt(j['id']),
        listing: Listing.fromJson(asJson(j['listing'])),
        role: asString(j['role'], 'buy'),
        amount: asDouble(j['amount']),
        amountLabel: asStringOrNull(j['amount_label']),
        otherUser: j['other_user'] is Map ? User.fromJson(asJson(j['other_user'])) : null,
        createdAt: asDate(j['created_at']),
      );
}

class MeStats {
  const MeStats({
    this.activeListings = 0,
    this.sold = 0,
    this.rating = 0,
    this.reviewsCount = 0,
    this.totalViews = 0,
    this.offersReceivedPending = 0,
    this.unreadMessages = 0,
  });

  final int activeListings;
  final int sold;
  final double rating;
  final int reviewsCount;
  final int totalViews;
  final int offersReceivedPending;
  final int unreadMessages;

  factory MeStats.fromJson(Object? raw) {
    final j = asJson(raw);
    return MeStats(
      activeListings: asInt(j['active_listings']),
      sold: asInt(j['sold']),
      rating: asDouble(j['rating']),
      reviewsCount: asInt(j['reviews_count']),
      totalViews: asInt(j['total_views']),
      offersReceivedPending: asInt(j['offers_received_pending']),
      unreadMessages: asInt(j['unread_messages']),
    );
  }
}

