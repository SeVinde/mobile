import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/core/models/models.dart';
import 'package:sevinde/features/chat/presentation/chat_logic.dart';

Offer offer({int id = 1, int from = 1, int to = 2, String status = 'pending', double amount = 1900}) =>
    Offer(id: id, conversationId: 1, listingId: 3, fromUserId: from, toUserId: to, amount: amount, status: status);

Message offerMsg(int id, Offer o, {bool mine = false}) => Message(id: id, conversationId: 1, senderId: o.fromUserId, type: 'offer', offer: o, isMine: mine);

void main() {
  const me = 1;

  test('convStatus urmează logica din design', () {
    ConvStatus st(Offer? o, {String role = 'buy', String conv = 'open', String listing = 'active'}) =>
        convStatusOf(conversationStatus: conv, role: role, listingStatus: listing, lastOffer: o, myId: me);

    expect(st(null).label, 'Disponibil');
    expect(st(offer(from: me)).label, 'Ofertă trimisă');
    expect(st(offer(from: 2, to: me)).label, 'Contraofertă primită');
    expect(st(offer(from: 2, to: me), role: 'sell').label, 'Ofertă primită');
    final acc = st(offer(status: 'accepted'));
    expect(acc.label, 'Rezervat pentru tine');
    expect(acc.positive, isTrue);
    expect(st(offer(status: 'declined')).label, 'În negociere');
    expect(st(null, conv: 'sold').label, 'Vândut');
  });

  test('badge-uri în lista de conversații', () {
    Conversation conv(Offer? o, {String role = 'buy', String status = 'open'}) =>
        Conversation(id: 1, listing: const Listing(id: 3, title: 'x'), role: role, status: status, lastOffer: o);

    expect(chatBadgeOf(conv(null), me), isNull);
    expect(chatBadgeOf(conv(offer(from: 2, to: me)), me)!.label, 'Contraofertă');
    expect(chatBadgeOf(conv(offer(from: 2, to: me)), me)!.hot, isTrue);
    expect(chatBadgeOf(conv(offer(from: 2, to: me), role: 'sell'), me)!.label, 'Ofertă nouă');
    expect(chatBadgeOf(conv(offer(from: me)), me)!.label, 'Ofertă trimisă');
    expect(chatBadgeOf(conv(offer(status: 'accepted')), me)!.label, 'Acceptată');
    expect(chatBadgeOf(conv(null, status: 'sold'), me)!.label, 'Vândut');
  });

  test('cardul de ofertă: tip și status', () {
    expect(offerKindLabel(mine: true, role: 'buy'), 'OFERTA TA');
    expect(offerKindLabel(mine: false, role: 'buy'), 'CONTRAOFERTĂ VÂNZĂTOR');
    expect(offerStatusLabel(offer(status: 'accepted'), mine: true), 'Acceptată · stabiliți predarea');
    expect(offerStatusLabel(offer(status: 'countered'), mine: true), 'Înlocuită de o contraofertă');
    expect(offerStatusLabel(offer(), mine: false), 'Așteaptă răspunsul tău');
    expect(offerStatusLabel(offer(), mine: true), 'În așteptare · expiră în 48 h');
  });

  test('o ofertă nouă marchează ofertele pending anterioare ca înlocuite', () {
    final msgs = applyCounterRule([
      offerMsg(1, offer(id: 1, from: me), mine: true),
      const Message(id: 2, conversationId: 1, senderId: 2, text: 'hm'),
      offerMsg(3, offer(id: 2, from: 2, to: me, amount: 2000)),
    ]);
    expect(msgs[0].offer!.status, 'countered');
    expect(msgs[2].offer!.status, 'pending');
  });

  test('ultima linie din listă', () {
    final c = Conversation(
      id: 1,
      listing: const Listing(id: 3, title: 'x'),
      lastMessage: Message(id: 9, conversationId: 1, senderId: me, type: 'offer', offer: offer(amount: 1900), isMine: true),
    );
    expect(lastLineOf(c, me), 'Tu: 1 900 lei');
  });
}
