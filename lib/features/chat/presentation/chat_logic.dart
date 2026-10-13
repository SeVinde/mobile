import '../../../core/format/format.dart';
import '../../../core/models/models.dart';

/// Statusul conversației afișat în banda cu anunțul (logica `convStatus` din design).
class ConvStatus {
  const ConvStatus(this.label, {this.positive = false});
  final String label;

  /// `true` → verde (`okSoft`/`ok`), altfel accent moale (`soft`/`acc`).
  final bool positive;
}

ConvStatus convStatusOf({
  required String conversationStatus,
  required String role,
  required String listingStatus,
  Offer? lastOffer,
  int? myId,
}) {
  if (conversationStatus == 'sold' || listingStatus == 'sold') return const ConvStatus('Vândut', positive: true);
  if (lastOffer == null) {
    if (conversationStatus == 'reserved' || listingStatus == 'reserved') return const ConvStatus('Rezervat');
    if (conversationStatus == 'closed') return const ConvStatus('Închisă');
    return const ConvStatus('Disponibil');
  }
  if (lastOffer.status == 'accepted') {
    return ConvStatus(role == 'buy' ? 'Rezervat pentru tine' : 'Rezervat', positive: true);
  }
  if (lastOffer.status == 'pending') {
    final mine = lastOffer.fromUserId == myId;
    if (mine) return const ConvStatus('Ofertă trimisă');
    return ConvStatus(role == 'buy' ? 'Contraofertă primită' : 'Ofertă primită');
  }
  return const ConvStatus('În negociere');
}

/// Badge-ul din lista de conversații.
class ChatBadge {
  const ChatBadge(this.label, {this.hot = false});
  final String label;

  /// `true` → necesită răspunsul meu (fundal `soft`, text `acc`).
  final bool hot;
}

ChatBadge? chatBadgeOf(Conversation c, int? myId) {
  if (c.status == 'sold' || c.listing.status == 'sold') return const ChatBadge('Vândut');
  final o = c.lastOffer;
  if (o == null) return null;
  if (o.status == 'accepted') return const ChatBadge('Acceptată');
  if (o.status == 'pending') {
    if (o.fromUserId != myId) return ChatBadge(c.role == 'buy' ? 'Contraofertă' : 'Ofertă nouă', hot: true);
    return const ChatBadge('Ofertă trimisă');
  }
  return null;
}

bool isMineMsg(Message m, int? myId) => m.isMine || (myId != null && m.senderId == myId);

String offerAmountLabel(Offer o) => o.amountLabel ?? fmtPrice(o.amount, currency: o.currency);

/// Ultima linie din rândul conversației.
String lastLineOf(Conversation c, int? myId) {
  final m = c.lastMessage;
  if (m == null) return 'Începe conversația';
  final mine = isMineMsg(m, myId);
  if (m.type == 'offer' && m.offer != null) return '${mine ? 'Tu: ' : ''}${offerAmountLabel(m.offer!)}';
  if (m.type == 'system' || m.senderId == null) return m.text;
  return '${mine ? 'Tu: ' : ''}${m.text}';
}

/// Eticheta tipului cardului de ofertă.
String offerKindLabel({required bool mine, required String role}) {
  if (mine) return 'OFERTA TA';
  return role == 'buy' ? 'CONTRAOFERTĂ VÂNZĂTOR' : 'OFERTĂ CUMPĂRĂTOR';
}

/// Eticheta statusului cardului de ofertă.
String offerStatusLabel(Offer o, {required bool mine, DateTime? now}) {
  switch (o.status) {
    case 'accepted':
      return 'Acceptată · stabiliți predarea';
    case 'declined':
      return 'Refuzată';
    case 'countered':
      return 'Înlocuită de o contraofertă';
    case 'expired':
      return 'Expirată';
  }
  if (!mine) return 'Așteaptă răspunsul tău';
  final exp = o.expiresAt;
  if (exp == null) return 'În așteptare · expiră în 48 h';
  final h = exp.difference(now ?? DateTime.now()).inMinutes / 60;
  if (h <= 0) return 'Expirată';
  return 'În așteptare · expiră în ${h < 1 ? '<1' : h.ceil()} h';
}

/// Când sosește o ofertă nouă, ofertele `pending` anterioare devin `countered`
/// (aceeași regulă ca pe server), ca UI-ul să fie consistent până la refresh.
List<Message> applyCounterRule(List<Message> msgs) {
  var lastOfferIdx = -1;
  for (var i = msgs.length - 1; i >= 0; i--) {
    if (msgs[i].isOffer) {
      lastOfferIdx = i;
      break;
    }
  }
  if (lastOfferIdx < 0) return msgs;
  return [
    for (var i = 0; i < msgs.length; i++)
      if (i < lastOfferIdx && msgs[i].isOffer && msgs[i].offer!.isPending) msgs[i].withOffer(msgs[i].offer!.copyWith(status: 'countered')) else msgs[i],
  ];
}
