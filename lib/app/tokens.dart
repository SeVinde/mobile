import 'package:flutter/material.dart';

/// Toate tokenurile de design din SPEC §1 (paleta „modern” din
/// `design/TarabaModern.dc.html`), pentru temele luminoasă și întunecată.
///
/// Widgeturile citesc culorile exclusiv prin `context.tk`.
@immutable
class AppTokens extends ThemeExtension<AppTokens> {
  const AppTokens({
    required this.isDark,
    required this.bg,
    required this.surf,
    required this.surf2,
    required this.ink,
    required this.mute,
    required this.line,
    required this.map,
    required this.acc,
    required this.accInk,
    required this.soft,
    required this.ok,
    required this.okSoft,
    required this.danger,
    required this.onDanger,
    required this.navBg,
    required this.tints,
    required this.shadow,
    required this.scrim,
    required this.photoBadgeBg,
    required this.photoBadgeFg,
    required this.knob,
    this.fontFamily,
    this.monoFontFamily,
  });

  final bool isDark;
  final Color bg;
  final Color surf;
  final Color surf2;
  final Color ink;
  final Color mute;
  final Color line;
  final Color map;
  final Color acc;
  final Color accInk;
  final Color soft;
  final Color ok;
  final Color okSoft;
  final Color danger;

  /// Text pe fundal `danger` (badge necitite).
  final Color onDanger;

  /// Fundalul translucid al barei de navigare (blur 16).
  final Color navBg;

  /// Nuanțe placeholder foto.
  final List<Color> tints;

  /// Culoarea de bază a umbrelor (`rgba(16,24,20,…)`).
  final Color shadow;

  /// Fundal semitransparent sub sheet-uri (`rgba(10,14,20,.5)`).
  final Color scrim;

  /// Contorul de fotografii (`rgba(0,0,0,.6)` + alb).
  final Color photoBadgeBg;
  final Color photoBadgeFg;

  /// Butonul rotund al comutatoarelor (alb).
  final Color knob;

  final String? fontFamily;
  final String? monoFontFamily;

  static const light = AppTokens(
    isDark: false,
    bg: Color(0xFFF3F5F2),
    surf: Color(0xFFFFFFFF),
    surf2: Color(0xFFF1F4F0),
    ink: Color(0xFF0F1A14),
    mute: Color(0xFF5B6760),
    line: Color(0xFFE3E8E3),
    map: Color(0xFFE8EEE8),
    acc: Color(0xFF0B7A55),
    accInk: Color(0xFFFFFFFF),
    soft: Color(0xFFE1F3EA),
    ok: Color(0xFF0B7A55),
    okSoft: Color(0xFFE1F3EA),
    danger: Color(0xFFC62F2F),
    onDanger: Color(0xFFFFFFFF),
    navBg: Color(0xDBFFFFFF), // rgba(255,255,255,.86)
    tints: [Color(0xFFDCE5DE), Color(0xFFD3DDD6), Color(0xFFE1E6DF), Color(0xFFD6E0DA)],
    shadow: Color(0xFF101814),
    scrim: Color(0x800A0E14),
    photoBadgeBg: Color(0x99000000),
    photoBadgeFg: Color(0xFFFFFFFF),
    knob: Color(0xFFFFFFFF),
  );

  static const dark = AppTokens(
    isDark: true,
    bg: Color(0xFF0B0F0D),
    surf: Color(0xFF141A17),
    surf2: Color(0xFF1B2320),
    ink: Color(0xFFE8EFEA),
    mute: Color(0xFF93A39A),
    line: Color(0xFF25302B),
    map: Color(0xFF111714),
    acc: Color(0xFF3DD69A),
    accInk: Color(0xFF04140D),
    soft: Color(0xFF123024),
    ok: Color(0xFF3DD69A),
    okSoft: Color(0xFF123024),
    danger: Color(0xFFF06A6A),
    onDanger: Color(0xFFFFFFFF),
    navBg: Color(0xDB141A17), // rgba(20,26,23,.86)
    tints: [Color(0xFF1F2A25), Color(0xFF1C2622), Color(0xFF232D28), Color(0xFF1E2924)],
    shadow: Color(0xFF000000),
    scrim: Color(0x800A0E14),
    photoBadgeBg: Color(0x99000000),
    photoBadgeFg: Color(0xFFFFFFFF),
    knob: Color(0xFFFFFFFF),
  );

  /// Nuanța placeholder pentru un id (stabilă).
  Color tintFor(int seed) => tints[seed.abs() % tints.length];

  /// `0 1px 2px rgba(16,24,20,.05)` – umbra secțiunilor.
  List<BoxShadow> get sectionShadow => [
        BoxShadow(color: shadow.withValues(alpha: isDark ? 0.25 : 0.05), offset: const Offset(0, 1), blurRadius: 2),
      ];

  /// `0 2px 8px rgba(16,24,20,.06)` – bara de căutare de pe Acasă.
  List<BoxShadow> get searchShadow => [
        BoxShadow(color: shadow.withValues(alpha: isDark ? 0.3 : 0.06), offset: const Offset(0, 2), blurRadius: 8),
      ];

  /// `0 1px 4px rgba(0,0,0,.15)` – butoanele rotunde peste galerie.
  List<BoxShadow> get floatShadow => [
        BoxShadow(color: shadow.withValues(alpha: 0.15), offset: const Offset(0, 1), blurRadius: 4),
      ];

  /// `0 4px 16px rgba(0,0,0,.12)` – cardul de pe hartă.
  List<BoxShadow> get cardShadow => [
        BoxShadow(color: shadow.withValues(alpha: 0.12), offset: const Offset(0, 4), blurRadius: 16),
      ];

  /// `0 1px 3px rgba(0,0,0,.12)` – pinii de pe hartă.
  List<BoxShadow> get pinShadow => [
        BoxShadow(color: shadow.withValues(alpha: 0.12), offset: const Offset(0, 1), blurRadius: 3),
      ];

  /// `0 1px 2px rgba(0,0,0,.25)` – butonul comutatorului.
  List<BoxShadow> get knobShadow => [
        BoxShadow(color: shadow.withValues(alpha: 0.25), offset: const Offset(0, 1), blurRadius: 2),
      ];

  @override
  AppTokens copyWith({String? fontFamily, String? monoFontFamily}) => AppTokens(
        isDark: isDark,
        bg: bg,
        surf: surf,
        surf2: surf2,
        ink: ink,
        mute: mute,
        line: line,
        map: map,
        acc: acc,
        accInk: accInk,
        soft: soft,
        ok: ok,
        okSoft: okSoft,
        danger: danger,
        onDanger: onDanger,
        navBg: navBg,
        tints: tints,
        shadow: shadow,
        scrim: scrim,
        photoBadgeBg: photoBadgeBg,
        photoBadgeFg: photoBadgeFg,
        knob: knob,
        fontFamily: fontFamily ?? this.fontFamily,
        monoFontFamily: monoFontFamily ?? this.monoFontFamily,
      );

  @override
  AppTokens lerp(covariant AppTokens? other, double t) {
    if (other == null) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppTokens(
      isDark: t < 0.5 ? isDark : other.isDark,
      bg: c(bg, other.bg),
      surf: c(surf, other.surf),
      surf2: c(surf2, other.surf2),
      ink: c(ink, other.ink),
      mute: c(mute, other.mute),
      line: c(line, other.line),
      map: c(map, other.map),
      acc: c(acc, other.acc),
      accInk: c(accInk, other.accInk),
      soft: c(soft, other.soft),
      ok: c(ok, other.ok),
      okSoft: c(okSoft, other.okSoft),
      danger: c(danger, other.danger),
      onDanger: c(onDanger, other.onDanger),
      navBg: c(navBg, other.navBg),
      tints: List.generate(tints.length, (i) => c(tints[i], other.tints[i])),
      shadow: c(shadow, other.shadow),
      scrim: c(scrim, other.scrim),
      photoBadgeBg: c(photoBadgeBg, other.photoBadgeBg),
      photoBadgeFg: c(photoBadgeFg, other.photoBadgeFg),
      knob: c(knob, other.knob),
      fontFamily: t < 0.5 ? fontFamily : other.fontFamily,
      monoFontFamily: t < 0.5 ? monoFontFamily : other.monoFontFamily,
    );
  }
}

extension AppTokensX on BuildContext {
  /// Tokenurile temei curente.
  AppTokens get tk => Theme.of(this).extension<AppTokens>() ?? AppTokens.light;
}
