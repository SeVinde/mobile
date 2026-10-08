import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/app/theme.dart';
import 'package:sevinde/app/tokens.dart';
import 'package:sevinde/core/models/models.dart';
import 'package:sevinde/core/ui/svg_icon.dart';
import 'package:sevinde/features/listing/presentation/widgets/listing_cards.dart';

Widget wrap(Widget child, {bool dark = false, double width = 175}) {
  useGoogleFonts = false;
  return MaterialApp(
    theme: buildTheme(dark ? AppTokens.dark : AppTokens.light),
    home: Scaffold(body: Center(child: SizedBox(width: width, child: child))),
  );
}

final now = DateTime.now();
final bike = Listing(
  id: 1,
  ref: 'SV-4821093',
  title: 'Bicicletă de oraș Pegas, cadru 52',
  price: 850,
  priceLabel: '850 lei',
  condition: 'used',
  acceptsOffers: true,
  city: 'Cluj-Napoca',
  area: 'Gheorgheni',
  distanceKm: 1.2,
  isPromoted: true,
  publishedAt: DateTime(now.year, now.month, now.day, 10, 24),
  category: const CategoryRef(id: 6, name: 'Sport & hobby'),
);

void main() {
  testWidgets('ListingGridCard afișează titlu, preț, meta și comută inima', (tester) async {
    var taps = 0;
    var favs = 0;
    await tester.pumpWidget(wrap(ListingGridCard(listing: bike, onTap: () => taps++, onToggleFav: () => favs++)));

    expect(find.text('Bicicletă de oraș Pegas, cadru 52'), findsOneWidget);
    expect(find.text('850 lei'), findsOneWidget);
    expect(find.text('Gheorgheni · 1,2 km · azi, 10:24'), findsOneWidget);
    expect(find.text('foto · sport & hobby'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Salvează anunțul'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(favs, 1);
    expect(taps, 0, reason: 'inima nu deschide anunțul');

    await tester.tap(find.text('850 lei'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(taps, 1);
  });

  testWidgets('inima activă este umplută cu culoarea de accent', (tester) async {
    await tester.pumpWidget(wrap(ListingGridCard(listing: bike, favorite: true, onToggleFav: () {})));
    final icon = tester.widget<SvgIcon>(find.byType(SvgIcon));
    expect(icon.fill, isTrue);
    expect(icon.color, AppTokens.light.acc);
    expect(tester.widget<HeartButton>(find.byType(HeartButton)).active, isTrue);
  });

  testWidgets('varianta compactă (Rezultate grilă) nu are inimă', (tester) async {
    await tester.pumpWidget(wrap(ListingGridCard(listing: bike, compact: true, onToggleFav: () {})));
    expect(find.byType(HeartButton), findsNothing);
    expect(find.text('850 lei'), findsOneWidget);
  });

  testWidgets('ListingRow: stare, „Acceptă oferte”, „Recomandat” – și în tema întunecată', (tester) async {
    for (final dark in [false, true]) {
      await tester.pumpWidget(wrap(ListingRow(listing: bike, onTap: () {}, onToggleFav: () {}), dark: dark, width: 390));
      expect(find.text('Utilizat'), findsOneWidget);
      expect(find.text('Acceptă oferte'), findsOneWidget);
      expect(find.text('Recomandat'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    // Și pe ecrane foarte înguste nu apare overflow.
    await tester.pumpWidget(wrap(ListingRow(listing: bike, onTap: () {}, onToggleFav: () {}), width: 300));
    expect(tester.takeException(), isNull);
  });

  test('priceLabelOf face fallback la fmtPrice', () {
    expect(priceLabelOf(const Listing(id: 2, title: 't', price: 1200)), '1 200 lei');
  });
}
