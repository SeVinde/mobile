import 'package:flutter/widgets.dart';

/// Parser minimal pentru atributul `d` al unui `<path>` SVG (viewBox 24×24):
/// suportă M L H V C S Q T A Z (absolut și relativ). Iconițele din design și
/// cele trimise de `/categories` (`icon`) sunt astfel de path-uri.
Path parseSvgPath(String d) {
  final path = Path();
  final tokens = RegExp(r'[MmLlHhVvCcSsQqTtAaZz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?')
      .allMatches(d)
      .map((m) => m.group(0)!)
      .toList();
  var i = 0;
  var cmd = '';
  var cx = 0.0, cy = 0.0; // punct curent
  var sx = 0.0, sy = 0.0; // începutul subpath-ului
  double? lcx, lcy; // ultimul punct de control (pentru S/T)
  var lastCmd = '';

  bool isCmd(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  double n() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (isCmd(tokens[i])) {
      cmd = tokens[i++];
    } else if (cmd.isEmpty) {
      i++;
      continue;
    }
    final rel = cmd.toLowerCase() == cmd;
    final c = cmd.toUpperCase();
    if (c == 'Z') {
      path.close();
      cx = sx;
      cy = sy;
      lcx = lcy = null;
      lastCmd = 'Z';
      continue;
    }
    if (i >= tokens.length || isCmd(tokens[i])) continue;
    switch (c) {
      case 'M':
        var x = n(), y = n();
        if (rel) {
          x += cx;
          y += cy;
        }
        path.moveTo(x, y);
        cx = sx = x;
        cy = sy = y;
        cmd = rel ? 'l' : 'L'; // perechile următoare sunt linii
        lcx = lcy = null;
      case 'L':
        var x = n(), y = n();
        if (rel) {
          x += cx;
          y += cy;
        }
        path.lineTo(x, y);
        cx = x;
        cy = y;
        lcx = lcy = null;
      case 'H':
        var x = n();
        if (rel) x += cx;
        path.lineTo(x, cy);
        cx = x;
        lcx = lcy = null;
      case 'V':
        var y = n();
        if (rel) y += cy;
        path.lineTo(cx, y);
        cy = y;
        lcx = lcy = null;
      case 'C':
        var x1 = n(), y1 = n(), x2 = n(), y2 = n(), x = n(), y = n();
        if (rel) {
          x1 += cx;
          y1 += cy;
          x2 += cx;
          y2 += cy;
          x += cx;
          y += cy;
        }
        path.cubicTo(x1, y1, x2, y2, x, y);
        lcx = x2;
        lcy = y2;
        cx = x;
        cy = y;
      case 'S':
        var x2 = n(), y2 = n(), x = n(), y = n();
        if (rel) {
          x2 += cx;
          y2 += cy;
          x += cx;
          y += cy;
        }
        final plx = lcx, ply = lcy;
        final prevCubic = 'CS'.contains(lastCmd.toUpperCase()) && plx != null && ply != null;
        final x1 = prevCubic ? 2 * cx - plx : cx;
        final y1 = prevCubic ? 2 * cy - ply : cy;
        path.cubicTo(x1, y1, x2, y2, x, y);
        lcx = x2;
        lcy = y2;
        cx = x;
        cy = y;
      case 'Q':
        var x1 = n(), y1 = n(), x = n(), y = n();
        if (rel) {
          x1 += cx;
          y1 += cy;
          x += cx;
          y += cy;
        }
        path.quadraticBezierTo(x1, y1, x, y);
        lcx = x1;
        lcy = y1;
        cx = x;
        cy = y;
      case 'T':
        var x = n(), y = n();
        if (rel) {
          x += cx;
          y += cy;
        }
        final plx = lcx, ply = lcy;
        final prevQuad = 'QT'.contains(lastCmd.toUpperCase()) && plx != null && ply != null;
        final x1 = prevQuad ? 2 * cx - plx : cx;
        final y1 = prevQuad ? 2 * cy - ply : cy;
        path.quadraticBezierTo(x1, y1, x, y);
        lcx = x1;
        lcy = y1;
        cx = x;
        cy = y;
      case 'A':
        final rx = n(), ry = n(), rot = n();
        final large = n() != 0, sweep = n() != 0;
        var x = n(), y = n();
        if (rel) {
          x += cx;
          y += cy;
        }
        path.arcToPoint(
          Offset(x, y),
          radius: Radius.elliptical(rx, ry),
          rotation: rot,
          largeArc: large,
          clockwise: sweep,
        );
        cx = x;
        cy = y;
        lcx = lcy = null;
      default:
        i++;
    }
    lastCmd = cmd;
  }
  return path;
}

final _cache = <String, Path>{};

Path _cached(String d) => _cache.putIfAbsent(d, () => parseSvgPath(d));

/// Iconiță desenată dintr-unul sau mai multe path-uri SVG (viewBox 24).
class SvgIcon extends StatelessWidget {
  const SvgIcon(
    this.paths, {
    super.key,
    this.size = 22,
    this.color,
    this.strokeWidth = 1.8,
    this.fill = false,
    this.semanticLabel,
  });

  /// Unul sau mai multe atribute `d`.
  final List<String> paths;
  final double size;
  final Color? color;
  final double strokeWidth;

  /// Umple forma (ex. inima activă) pe lângă contur.
  final bool fill;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = color ?? DefaultTextStyle.of(context).style.color ?? const Color(0xFF000000);
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: _SvgPainter(paths, c, strokeWidth, fill)),
      ),
    );
  }
}

class _SvgPainter extends CustomPainter {
  _SvgPainter(this.paths, this.color, this.strokeWidth, this.fill);
  final List<String> paths;
  final Color color;
  final double strokeWidth;
  final bool fill;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.save();
    canvas.scale(s, s);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    for (final d in paths) {
      final p = _cached(d);
      if (fill) canvas.drawPath(p, fillPaint);
      canvas.drawPath(p, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SvgPainter old) =>
      old.color != color || old.strokeWidth != strokeWidth || old.fill != fill || old.paths != paths;
}

/// Cerc ca path SVG.
String circle(double cx, double cy, double r) =>
    'M${cx - r} ${cy}a$r $r 0 1 0 ${2 * r} 0a$r $r 0 1 0 ${-2 * r} 0';

/// Path-urile iconițelor din `design/TarabaModern.dc.html`.
abstract final class Ic {
  static final pin = ['M12 21s-7-6-7-11a7 7 0 0 1 14 0c0 5-7 11-7 11z', circle(12, 10, 2.5)];
  static const chevronDown = ['M6 9l6 6 6-6'];
  static const chevronRight = ['M9 5l7 7-7 7'];
  static const back = ['M15 5l-7 7 7 7'];
  static const close = ['M6 6l12 12M18 6L6 18'];
  static const bell = ['M6 16V11a6 6 0 0 1 12 0v5l2 2H4z', 'M10 21h4'];
  static final search = [circle(11, 11, 7), 'M20 20l-4-4'];
  static final sliders = [
    'M4 6h10M18 6h2M4 12h4M12 12h8M4 18h12M20 18h0',
    circle(16, 6, 2),
    circle(10, 12, 2),
    circle(18, 18, 2),
  ];
  static const heart = ['M12 20s-7-4.4-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.6-7 10-7 10z'];
  static const filter = ['M4 6h16M7 12h10M10 18h4'];
  static const sort = ['M7 4v16M3 16l4 4 4-4M17 20V4M13 8l4-4 4 4'];
  static const list = ['M4 6h4M4 12h4M4 18h4M11 6h9M11 12h9M11 18h9'];
  static const grid = ['M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z'];
  static const map = ['M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2zM9 4v14M15 6v14'];
  static const share = ['M12 4v11M7 9l5-5 5 5M5 14v6h14v-6'];
  static const check = ['M5 12l5 5 9-10'];
  static const phone = [
    'M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a1 1 0 0 1-1 1A16 16 0 0 1 4 5a1 1 0 0 1 1-1z',
  ];
  static const plus = ['M12 5v14M5 12h14'];
  static const minus = ['M5 12h14'];
  static const home = ['M4 11l8-7 8 7v9h-5v-6H9v6H4z'];
  static const chat = ['M5 5h14v10H9l-4 4z'];
  static final user = [circle(12, 8, 4), 'M4 21c1-4 4.5-6 8-6s7 2 8 6'];
  static const send = ['M4 12l16-8-6 16-2-7z'];
  static const listings = ['M4 5h16v14H4zM8 9h8M8 13h8M8 17h4'];
  static const offers = ['M4 7h16v12H4zM4 7l8 6 8-6'];
  static final clock = [circle(12, 12, 8), 'M12 8v4l3 2'];
  static final camera = ['M4 8h4l2-3h4l2 3h4v11H4z', circle(12, 13, 3.5)];
  static final image = ['M4 5h16v14H4zM4 16l5-5 4 4 3-3 4 4', circle(15.5, 9, 1.5)];
  static const trash = ['M5 7h14M10 7V4h4v3M7 7l1 13h8l1-13'];
  static const edit = ['M4 20h4L19 9l-4-4L4 16z'];
  static const flag = ['M5 21V4h11l-2 4 2 4H5'];
  static const lock = ['M6 11h12v9H6zM9 11V8a3 3 0 0 1 6 0v3'];
  static final help = [circle(12, 12, 8), 'M9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.7.3-1 .8-1 1.5v.7M12 17h0'];
  static final eye = ['M2 12s4-7 10-7 10 7 10 7-4 7-10 7S2 12 2 12z', circle(12, 12, 3)];
  static const tag = ['M4 4h8l8 8-8 8-8-8z'];
  static const logout = ['M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10'];
  static final star = ['M12 4l2.4 5 5.6.6-4.2 3.8 1.2 5.6L12 16.2 7 19l1.2-5.6L4 9.6 9.6 9z'];
  static final moreDots = [circle(5, 12, 1), circle(12, 12, 1), circle(19, 12, 1)];
  static const reorder = ['M4 8h16M4 16h16'];
  static final location = [circle(12, 12, 3), 'M12 2v4M12 18v4M2 12h4M18 12h4'];
}

/// Iconițele categoriilor rădăcină (fallback dacă API-ul nu trimite `icon`).
const categoryIconFallback = {
  'Auto': 'M5 16l1.5-5h11l1.5 5M4 16h16v3H4zM7 19v1M17 19v1',
  'Imobiliare': 'M5 21V5h9v16M14 9h5v12M8 9h3M8 13h3M8 17h3',
  'Electronice': 'M9 3h6a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H9a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2zM11 18h2',
  'Casă & grădină': 'M4 11v6h16v-6M6 11V8h12v3M6 17v2M18 17v2',
  'Modă': 'M8 4l-4 3 2 3 2-1v11h8V9l2 1 2-3-4-3-2 2h-4z',
  'Sport & hobby': 'M12 4a8 8 0 1 0 0 16a8 8 0 1 0 0-16M4 12h16M12 4c3 3 3 13 0 16M12 4c-3 3-3 13 0 16',
  'Locuri de muncă': 'M4 7h16v12H4zM9 7V5h6v2M4 12h16',
  'Servicii': 'M14 6a4 4 0 0 0 5 5l-8 8-3-3 8-8a4 4 0 0 1-2-2z',
};

/// Path-ul iconiței pentru o categorie: `icon` dacă arată ca un path SVG, altfel fallback.
String categoryIconPath(String name, String? icon) {
  if (icon != null && RegExp(r'^\s*[Mm]').hasMatch(icon)) return icon;
  return categoryIconFallback[name] ?? 'M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z';
}
