/// Formatare în stil românesc: separator de mii = spațiu, zecimale cu virgulă.
library;

String _group(String digits) {
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(' ');
    b.write(digits[i]);
  }
  return b.toString();
}

/// `48210` → `48 210`.
String fmtNumber(num value) {
  final neg = value < 0;
  final s = _group(value.abs().round().toString());
  return neg ? '-$s' : s;
}

/// Simbolul afișat pentru o monedă.
String currencyLabel(String currency) => switch (currency.toUpperCase()) {
      'RON' || 'LEI' || '' => 'lei',
      'EUR' => '€',
      'USD' => r'$',
      _ => currency,
    };

/// `fmtPrice(850)` → `850 lei`, `fmtPrice(1200)` → `1 200 lei`,
/// `fmtPrice(12.5)` → `12,50 lei`, `fmtPrice(110000, currency: 'EUR')` → `110 000 €`.
String fmtPrice(num value, {String currency = 'RON'}) {
  final neg = value < 0;
  final abs = value.abs();
  final whole = abs.truncate();
  final cents = ((abs - whole) * 100).round();
  var out = _group(whole.toString());
  if (cents > 0 && cents < 100) out = '$out,${cents.toString().padLeft(2, '0')}';
  if (cents == 100) out = _group((whole + 1).toString());
  return '${neg ? '-' : ''}$out ${currencyLabel(currency)}';
}

/// `4.85` → `4,9`; `5` → `5,0`.
String fmtDecimal(num value, [int digits = 1]) => value.toStringAsFixed(digits).replaceAll('.', ',');

/// `1200` → `1,2k`, `950` → `950`, `2500000` → `2,5M`.
String fmtCompact(num value) {
  if (value >= 1000000) return '${_trim(value / 1000000)}M';
  if (value >= 1000) return '${_trim(value / 1000)}k';
  return value.round().toString();
}

String _trim(num v) {
  final s = v.toStringAsFixed(1);
  return (s.endsWith('.0') ? s.substring(0, s.length - 2) : s).replaceAll('.', ',');
}

/// `1.234` → `1,2 km`, `12.4` → `12 km`.
String fmtKm(double km) {
  if (km < 10) return '${fmtDecimal(km)} km';
  return '${km.round()} km';
}

const _months = ['ian.', 'feb.', 'mar.', 'apr.', 'mai', 'iun.', 'iul.', 'aug.', 'sept.', 'oct.', 'nov.', 'dec.'];
const _monthsLong = [
  'ianuarie', 'februarie', 'martie', 'aprilie', 'mai', 'iunie',
  'iulie', 'august', 'septembrie', 'octombrie', 'noiembrie', 'decembrie',
];

String hhmm(DateTime t) => '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

String _two(int n) => n.toString().padLeft(2, '0');

int _dayDiff(DateTime t, DateTime now) {
  final a = DateTime(t.year, t.month, t.day);
  final b = DateTime(now.year, now.month, now.day);
  return b.difference(a).inHours ~/ 24;
}

/// Data scurtă: `30 sept.` (anul doar dacă diferă de cel curent).
String shortDate(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final base = '${t.day} ${_months[t.month - 1]}';
  return t.year == n.year ? base : '$base ${t.year}';
}

/// `azi, 10:24` / `ieri, 18:02` / `30 sept.`
String relativeTime(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final d = _dayDiff(t, n);
  final time = '${_two(t.hour)}:${_two(t.minute)}';
  if (d <= 0) return 'azi, $time';
  if (d == 1) return 'ieri, $time';
  return shortDate(t, now: n);
}

/// Pentru liste de conversații: `10:24` / `ieri` / `30 sept.`
String shortTime(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final d = _dayDiff(t, n);
  if (d <= 0) return '${_two(t.hour)}:${_two(t.minute)}';
  if (d == 1) return 'ieri';
  return shortDate(t, now: n);
}

/// Separator de zi în conversație: `AZI` / `IERI` / `30 SEPT.`
String dayLabel(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final d = _dayDiff(t, n);
  if (d <= 0) return 'AZI';
  if (d == 1) return 'IERI';
  return shortDate(t, now: n).toUpperCase();
}

/// `august 2026`
String monthYear(DateTime t) => '${_monthsLong[t.month - 1]} ${t.year}';

/// `Ioana Mureșan` → `IM`.
String initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.characters2.toUpperCase();
  return (parts.first[0] + parts.last[0]).toUpperCase();
}

extension on String {
  String get characters2 => length <= 2 ? this : substring(0, 2);
}

/// Pluralul românesc: 1 anunț, 2 anunțuri, 20 de anunțuri, 48 210 anunțuri.
String plural(int n, String one, String many) {
  if (n == 1) return '${fmtNumber(n)} $one';
  final rest = n % 100;
  final de = n >= 20 && (rest == 0 || rest >= 20);
  return '${fmtNumber(n)} ${de ? 'de ' : ''}$many';
}

/// Din `response_time_label` derivă varianta scurtă („~1 oră”) și lungă
/// („răspunde de obicei în 1 oră”).
({String short, String long}) responseLabels(String? label) {
  final l = label?.trim() ?? '';
  // Backend-ul trimite „–” când nu are date.
  if (l.isEmpty || l == '–' || l == '-' || l == '—') return (short: '—', long: 'vânzător nou');
  if (l.startsWith('<')) return (short: l, long: 'răspunde de obicei în mai puțin de o oră');
  if (l.startsWith('răspunde')) {
    final idx = l.lastIndexOf(' în ');
    final short = idx >= 0 ? '~${l.substring(idx + 4)}' : l;
    return (short: short.replaceAll('aceeași zi', 'o zi'), long: l);
  }
  final short = l.startsWith('~') ? l : '~$l';
  return (short: short, long: 'răspunde de obicei în ${l.replaceFirst('~', '')}');
}
