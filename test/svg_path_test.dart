import 'package:flutter_test/flutter_test.dart';
import 'package:sevinde/core/ui/svg_icon.dart';

void main() {
  test('toate iconițele din design se parsează și au dimensiune', () {
    final all = <String>[
      ...Ic.pin, ...Ic.chevronDown, ...Ic.bell, ...Ic.search, ...Ic.sliders, ...Ic.heart, ...Ic.filter,
      ...Ic.sort, ...Ic.list, ...Ic.grid, ...Ic.map, ...Ic.share, ...Ic.check, ...Ic.phone, ...Ic.plus,
      ...Ic.home, ...Ic.chat, ...Ic.user, ...Ic.send, ...Ic.listings, ...Ic.offers, ...Ic.clock,
      ...Ic.camera, ...Ic.image, ...Ic.trash, ...Ic.edit, ...Ic.star, ...categoryIconFallback.values,
    ];
    for (final d in all) {
      final b = parseSvgPath(d).getBounds();
      expect(b.width + b.height, greaterThan(0), reason: d);
      expect(b.left, greaterThanOrEqualTo(-1), reason: d);
      expect(b.right, lessThanOrEqualTo(25), reason: d);
    }
  });

  test('arcele și comenzile relative/netede', () {
    final p = parseSvgPath('M12 21s-7-6-7-11a7 7 0 0 1 14 0c0 5-7 11-7 11z');
    final b = p.getBounds();
    expect(b.left, closeTo(5, 0.5));
    expect(b.right, closeTo(19, 0.5));
    expect(b.top, closeTo(3, 0.6));
    expect(b.bottom, closeTo(21, 0.5));
  });

  test('categoryIconPath folosește iconița din API sau fallback', () {
    expect(categoryIconPath('Auto', 'M1 1h2'), 'M1 1h2');
    expect(categoryIconPath('Auto', 'car'), categoryIconFallback['Auto']);
    expect(categoryIconPath('Necunoscut', null), isNotEmpty);
  });
}
