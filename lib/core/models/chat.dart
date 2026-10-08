import 'json.dart';
import 'listing.dart';
import 'user.dart';

class Offer {
  const Offer({
    required this.id,
    required this.conversationId,
    required this.listingId,
    required this.fromUserId,
    required this.toUserId,
    required this.amount,
    this.currency = 'RON',
    this.amountLabel,
    this.status = 'pending',
    this.expiresAt,
    this.createdAt,
  });

  final int id;
  final int conversationId;
  final int listingId;
  final int fromUserId;
  final int toUserId;
  final double amount;
  final String currency;
  final String? amountLabel;

  /// `pending` | `accepted` | `declined` | `countered` | `expired`
  final String status;
  final DateTime? expiresAt;
  final DateTime? createdAt;

  bool get isPending => status == 'pending';

  factory Offer.fromJson(Json j) => Offer(
        id: asInt(j['id']),
        conversationId: asInt(j['conversation_id']),
        listingId: asInt(j['listing_id']),
        fromUserId: asInt(j['from_user_id']),
        toUserId: asInt(j['to_user_id']),
        amount: asDouble(j['amount']),
        currency: asString(j['currency'], 'RON'),
        amountLabel: asStringOrNull(j['amount_label']),
        status: asString(j['status'], 'pending'),
        expiresAt: asDate(j['expires_at']),
        createdAt: asDate(j['created_at']),
      );

  Offer copyWith({String? status}) => Offer(
        id: id,
        conversationId: conversationId,
        listingId: listingId,
        fromUserId: fromUserId,
        toUserId: toUserId,
        amount: amount,
        currency: currency,
        amountLabel: amountLabel,
        status: status ?? this.status,
        expiresAt: expiresAt,
        createdAt: createdAt,
      );
}

class Message {
  const Message({
    required this.id,
    required this.conversationId,
    this.senderId,
    this.type = 'text',
    this.text = '',
    this.offer,
    this.createdAt,
    this.readAt,
    this.isMine = false,
  });

  final int id;
  final int conversationId;
  final int? senderId;

  /// `text` | `offer` | `system`
  final String type;
  final String text;
  final Offer? offer;
  final DateTime? createdAt;
  final DateTime? readAt;
  final bool isMine;

  bool get isSystem => type == 'system' || senderId == null && type != 'offer';
  bool get isOffer => type == 'offer' && offer != null;

  factory Message.fromJson(Json j) => Message(
        id: asInt(j['id']),
        conversationId: asInt(j['conversation_id']),
        senderId: asIntOrNull(j['sender_id']),
        type: asString(j['type'], 'text'),
        text: asString(j['text']),
        offer: j['offer'] is Map ? Offer.fromJson(asJson(j['offer'])) : null,
        createdAt: asDate(j['created_at']),
        readAt: asDate(j['read_at']),
        isMine: asBool(j['is_mine']),
      );

  Message withOffer(Offer o) => Message(
        id: id,
        conversationId: conversationId,
        senderId: senderId,
        type: type,
        text: text,
        offer: o,
        createdAt: createdAt,
        readAt: readAt,
        isMine: isMine,
      );
}

class Conversation {
  const Conversation({
    required this.id,
    required this.listing,
    this.buyer,
    this.seller,
    this.otherUser,
    this.role = 'buy',
    this.status = 'open',
    this.unreadCount = 0,
    this.lastMessage,
    this.lastOffer,
    this.lastMessageAt,
    this.isBlocked = false,
    this.blockedByOther = false,
  });

  final int id;
  final Listing listing;
  final User? buyer;
  final User? seller;
  final User? otherUser;

  /// `buy` | `sell` – din perspectiva apelantului.
  final String role;

  /// `open` | `reserved` | `sold` | `closed`
  final String status;
  final int unreadCount;
  final Message? lastMessage;
  final Offer? lastOffer;
  final DateTime? lastMessageAt;

  /// Eu l-am blocat pe celălalt participant.
  final bool isBlocked;

  /// Celălalt participant m-a blocat.
  final bool blockedByOther;

  /// Mesajele și ofertele nu mai sunt posibile (blocare în orice sens).
  bool get isContactBlocked => isBlocked || blockedByOther;

  bool get isSeller => role == 'sell';

  Conversation copyWith({bool? isBlocked, bool? blockedByOther}) => Conversation(
        id: id,
        listing: listing,
        buyer: buyer,
        seller: seller,
        otherUser: otherUser,
        role: role,
        status: status,
        unreadCount: unreadCount,
        lastMessage: lastMessage,
        lastOffer: lastOffer,
        lastMessageAt: lastMessageAt,
        isBlocked: isBlocked ?? this.isBlocked,
        blockedByOther: blockedByOther ?? this.blockedByOther,
      );

  factory Conversation.fromJson(Json j) => Conversation(
        id: asInt(j['id']),
        listing: Listing.fromJson(asJson(j['listing'])),
        buyer: j['buyer'] is Map ? User.fromJson(asJson(j['buyer'])) : null,
        seller: j['seller'] is Map ? User.fromJson(asJson(j['seller'])) : null,
        otherUser: j['other_user'] is Map ? User.fromJson(asJson(j['other_user'])) : null,
        role: asString(j['role'], 'buy'),
        status: asString(j['status'], 'open'),
        unreadCount: asInt(j['unread_count']),
        lastMessage: j['last_message'] is Map ? Message.fromJson(asJson(j['last_message'])) : null,
        lastOffer: j['last_offer'] is Map ? Offer.fromJson(asJson(j['last_offer'])) : null,
        lastMessageAt: asDate(j['last_message_at']),
        isBlocked: asBool(j['is_blocked']),
        blockedByOther: asBool(j['blocked_by_other']),
      );
}
