import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/core/format/format.dart';

void main() {
  group('fmtPrice', () {
    test('formatează lei cu separator de mii = spațiu', () {
      expect(fmtPrice(850), '850 lei');
      expect(fmtPrice(1200), '1 200 lei');
      expect(fmtPrice(48210), '48 210 lei');
      expect(fmtPrice(1350000), '1 350 000 lei');
      expect(fmtPrice(0), '0 lei');
    });

    test('zecimale cu virgulă doar când există', () {
      expect(fmtPrice(12.5), '12,50 lei');
      expect(fmtPrice(1999.99), '1 999,99 lei');
      expect(fmtPrice(85.0), '85 lei');
    });

    test('alte monede', () {
      expect(fmtPrice(110000, currency: 'EUR'), '110 000 €');
      expect(fmtPrice(5, currency: 'ron'), '5 lei');
    });

    test('fmtNumber / fmtCompact / fmtDecimal / fmtKm', () {
      expect(fmtNumber(48210), '48 210');
      expect(fmtCompact(1200), '1,2k');
      expect(fmtCompact(950), '950');
      expect(fmtCompact(2000), '2k');
      expect(fmtDecimal(4.9), '4,9');
      expect(fmtKm(1.234), '1,2 km');
      expect(fmtKm(12.4), '12 km');
    });
  });

  group('relativeTime', () {
    final now = DateTime(2026, 10, 8, 15, 30);

    test('azi', () {
      expect(relativeTime(DateTime(2026, 10, 8, 10, 24), now: now), 'azi, 10:24');
      expect(relativeTime(DateTime(2026, 10, 8, 8, 5), now: now), 'azi, 08:05');
    });

    test('ieri', () {
      expect(relativeTime(DateTime(2026, 10, 7, 18, 2), now: now), 'ieri, 18:02');
      expect(relativeTime(DateTime(2026, 10, 7, 0, 1), now: now), 'ieri, 00:01');
    });

    test('dată scurtă în română', () {
      expect(relativeTime(DateTime(2026, 9, 30, 12), now: now), '30 sept.');
      expect(relativeTime(DateTime(2026, 5, 2, 12), now: now), '2 mai');
      expect(relativeTime(DateTime(2026, 1, 15), now: now), '15 ian.');
      expect(relativeTime(DateTime(2025, 12, 24), now: now), '24 dec. 2025');
    });

    test('trecerea în anul nou: 31 dec → ieri', () {
      expect(relativeTime(DateTime(2025, 12, 31, 22, 15), now: DateTime(2026, 1, 1, 9)), 'ieri, 22:15');
    });

    test('shortTime și dayLabel', () {
      expect(shortTime(DateTime(2026, 10, 8, 11, 2), now: now), '11:02');
      expect(shortTime(DateTime(2026, 10, 7, 11, 2), now: now), 'ieri');
      expect(shortTime(DateTime(2026, 9, 30, 11, 2), now: now), '30 sept.');
      expect(dayLabel(DateTime(2026, 10, 8, 1), now: now), 'AZI');
      expect(dayLabel(DateTime(2026, 10, 7, 1), now: now), 'IERI');
      expect(dayLabel(DateTime(2026, 9, 30, 1), now: now), '30 SEPT.');
    });
  });

  group('diverse', () {
    test('plural românesc', () {
      expect(plural(1, 'anunț', 'anunțuri'), '1 anunț');
      expect(plural(6, 'anunț', 'anunțuri'), '6 anunțuri');
      expect(plural(20, 'anunț', 'anunțuri'), '20 de anunțuri');
      expect(plural(48210, 'anunț', 'anunțuri'), '48 210 anunțuri');
      expect(plural(101, 'anunț', 'anunțuri'), '101 anunțuri');
      expect(plural(120, 'anunț', 'anunțuri'), '120 de anunțuri');
    });

    test('inițiale', () {
      expect(initials('Ioana Mureșan'), 'IM');
      expect(initials('andrei pop'), 'AP');
      expect(initials('Radu'), 'RA');
      expect(initials('  '), '?');
    });

    test('etichete timp de răspuns', () {
      expect(responseLabels('răspunde de obicei în 1 oră'), (short: '~1 oră', long: 'răspunde de obicei în 1 oră'));
      expect(responseLabels('~5 ore').short, '~5 ore');
      expect(responseLabels(null).short, '—');
      expect(responseLabels('–'), (short: '—', long: 'vânzător nou'));
      expect(responseLabels('< 1 oră').short, '< 1 oră');
    });
  });
}
