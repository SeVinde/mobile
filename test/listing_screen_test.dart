import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/core/api/api_exception.dart';
import 'package:sevinde/features/listing/presentation/listing_screen.dart';

import 'support/fake_api.dart';

Map<String, dynamic> listingJson() => {
      'id': 3,
      'ref': 'SV-4822310',
      'title': 'iPhone 13, 128 GB, baterie 89%',
      'description': 'Fără zgârieturi pe ecran, a stat permanent în husă. Factură disponibilă.',
      'price': 2100,
      'currency': 'RON',
      'price_label': '2 100 lei',
      'condition': 'used',
      'accepts_offers': true,
      'status': 'active',
      'category': {'id': 12, 'name': 'Telefoane', 'slug': 'telefoane', 'parent_id': 3},
      'city': 'Cluj-Napoca',
      'area': 'Zorilor',
      'distance_km': 3.4,
      'views_count': 540,
      'images': [],
      'specs': [
        {'key': 'Memorie', 'value': '128 GB'},
        {'key': 'Stare baterie', 'value': '89%'},
      ],
      'seller': {
        'id': 2,
        'name': 'Radu Pop',
        'email_verified': true,
        'phone_verified': true,
        'stats': {'sold': 14, 'rating': 4.7, 'reviews_count': 12, 'response_time_label': 'răspunde de obicei în 5 ore'},
      },
      'published_at': DateTime.now().toUtc().toIso8601String(),
    };

void main() {
  testWidgets('pagina anunțului se randează la 390 px (light + dark)', (tester) async {
    await setPhoneSize(tester);
    for (final dark in [false, true]) {
      final api = FakeApiClient(handler: (m, p, b) async => listingJson());
      await pumpApp(tester, const ListingScreen(id: 3), api: api, dark: dark);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(api.calls.first.path, '/listings/3');
      expect(find.text('2 100 lei'), findsOneWidget);
      expect(find.text('iPhone 13, 128 GB, baterie 89%'), findsOneWidget);
      expect(find.text('Acceptă oferte'), findsOneWidget);
      expect(find.text('Specificații'), findsOneWidget);
      expect(find.text('Memorie'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Radu Pop'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Radu Pop'), findsOneWidget);
      expect(find.text('★ 4,7'), findsOneWidget);
      expect(find.text('~5 ore'), findsOneWidget);
      expect(find.text('Mesaj'), findsOneWidget);
      expect(find.text('Fă o ofertă'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('ID SV-4822310'), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text('Raportează anunțul'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('eroare la încărcare → „Reîncearcă” reface cererea', (tester) async {
    await setPhoneSize(tester);
    var fail = true;
    final api = FakeApiClient(handler: (m, p, b) async {
      if (fail) throw const ApiException(code: 'not_found', message: 'Anunțul nu există.', statusCode: 404);
      return listingJson();
    });
    await pumpApp(tester, const ListingScreen(id: 3), api: api);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Anunțul nu există.'), findsOneWidget);

    fail = false;
    await tester.tap(find.text('Reîncearcă'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('2 100 lei'), findsOneWidget);
  });
}
