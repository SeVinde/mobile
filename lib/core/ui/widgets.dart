import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/tokens.dart';
import '../api/api_exception.dart';
import '../api/asset_url.dart';
import '../format/format.dart';
import 'svg_icon.dart';

const tabular = [FontFeature.tabularFigures()];

/// Înălțimea barei de stare (design: 47 px).
double topInset(BuildContext c) => MediaQuery.paddingOf(c).top;

/// Fâșie peste zona barei de status, pentru ecranele al căror header derulează
/// odată cu conținutul (Acasă, Anunț).
///
/// Pe Android 15 aplicația rulează forțat edge-to-edge, iar bara de status e
/// transparentă: fără fâșia asta, conținutul derulat trece pe sub ceas și
/// iconițe. Se pune ca ultim copil (peste conținut) într-un `Stack` care ocupă
/// tot ecranul. Pe iOS nu desenează nimic, ca aspectul de acolo să rămână cel
/// din design.
///
/// [opacity] (0–1) permite apariția treptată (ex. peste galeria anunțului).
class StatusBarScrim extends StatelessWidget {
  const StatusBarScrim({super.key, required this.color, this.opacity});
  final Color color;
  final ValueListenable<double>? opacity;

  @override
  Widget build(BuildContext context) {
    final h = topInset(context);
    final android = Theme.of(context).platform == TargetPlatform.android;
    if (!android || h <= 0) return const Positioned(top: 0, left: 0, child: SizedBox.shrink());
    final tk = context.tk;
    Widget bar(double a) => ColoredBox(color: color.withValues(alpha: color.a * a.clamp(0.0, 1.0)));
    Widget child = IgnorePointer(
      child: opacity == null ? bar(1) : ValueListenableBuilder<double>(valueListenable: opacity!, builder: (_, a, _) => bar(a)),
    );
    if (opacity == null) {
      child = AnnotatedRegion<SystemUiOverlayStyle>(
        value: (tk.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(statusBarColor: Colors.transparent),
        child: child,
      );
    }
    return Positioned(top: 0, left: 0, right: 0, height: h, child: child);
  }
}

/// Spațiul de jos al barelor de acțiune (design: 28 px pe iPhone cu home indicator).
double bottomPad(BuildContext c) {
  final b = MediaQuery.paddingOf(c).bottom;
  return b > 0 ? math.max(b - 6, 12) : 12;
}

/// Zonă apăsabilă cu feedback de opacitate (echivalentul `a:hover{opacity:.8}`).
class Tap extends StatefulWidget {
  const Tap({super.key, required this.child, this.onTap, this.onLongPress, this.semanticLabel});
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTapCancel: enabled ? () => setState(() => _down = false) : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 90),
          opacity: _down ? 0.7 : 1,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Card de secțiune: `surf`, radius 18, margin 0 12, umbră discretă.
class Section extends StatelessWidget {
  const Section({super.key, required this.child, this.padding = EdgeInsets.zero, this.margin = const EdgeInsets.symmetric(horizontal: 12)});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Container(
      margin: margin,
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: tk.surf, borderRadius: BorderRadius.circular(18), boxShadow: tk.sectionShadow),
      child: child,
    );
  }
}

/// Rândul de titlu al unei secțiuni: „Căutări salvate … Toate (3)”.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.trailing});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink))),
        ?trailing,
        if (action != null)
          Tap(
            onTap: onAction,
            child: Text(action!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.acc)),
          ),
      ],
    );
  }
}

enum PillKind { primary, outline, accentOutline, danger }

/// Buton „pastilă” (50 / radius 25).
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    this.onTap,
    this.kind = PillKind.primary,
    this.height = 50,
    this.loading = false,
    this.icon,
    this.fontSize = 15,
  });

  final String label;
  final VoidCallback? onTap;
  final PillKind kind;
  final double height;
  final bool loading;
  final List<String>? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final (bg, fg, bd) = switch (kind) {
      PillKind.primary => (tk.acc, tk.accInk, tk.acc),
      PillKind.outline => (Colors.transparent, tk.ink, tk.line),
      PillKind.accentOutline => (Colors.transparent, tk.acc, tk.acc),
      PillKind.danger => (Colors.transparent, tk.danger, tk.line),
    };
    final disabled = onTap == null && !loading;
    return Tap(
      onTap: loading ? null : onTap,
      child: Opacity(
        opacity: disabled ? 0.5 : 1,
        child: Container(
          height: height,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(height / 2),
            border: Border.all(color: bd),
          ),
          child: loading
              ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: fg))
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[SvgIcon(icon!, size: 16, color: fg), const SizedBox(width: 6)],
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: fg),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Etichetă mică: „Acceptă oferte”, „3 noi”, „Preț redus cu 150 lei”.
class Tag extends StatelessWidget {
  const Tag(this.label, {super.key, this.bg, this.fg, this.fontSize = 11, this.padding, this.radius = 6, this.weight = FontWeight.w600});
  final String label;
  final Color? bg;
  final Color? fg;
  final double fontSize;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Container(
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: bg ?? tk.soft, borderRadius: BorderRadius.circular(radius)),
      child: Text(label, style: TextStyle(fontSize: fontSize, fontWeight: weight, color: fg ?? tk.acc, height: 1.35)),
    );
  }
}

/// Comutator 44×26 din design.
class SvSwitch extends StatelessWidget {
  const SvSwitch({super.key, required this.value, this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Semantics(
      toggled: value,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 44,
          height: 26,
          decoration: BoxDecoration(color: value ? tk.acc : tk.line, borderRadius: BorderRadius.circular(13)),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 160),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              margin: const EdgeInsets.all(3),
              width: 20,
              height: 20,
              decoration: BoxDecoration(color: tk.knob, shape: BoxShape.circle, boxShadow: tk.knobShadow),
            ),
          ),
        ),
      ),
    );
  }
}

/// Control segmentat (Stare: Nou / Ca nou / Utilizat; Temă).
class Segmented<T> extends StatelessWidget {
  const Segmented({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.height = 40,
    this.fontSize = 14,
    this.expand = true,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
  });

  final Map<T, String> options;
  final T? selected;
  final ValueChanged<T> onSelect;
  final double height;
  final double fontSize;
  final bool expand;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final entries = options.entries.toList();
    final children = <Widget>[];
    for (var i = 0; i < entries.length; i++) {
      final e = entries[i];
      final active = e.key == selected;
      final cell = Tap(
        onTap: () => onSelect(e.key),
        child: Container(
          height: height,
          padding: padding,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? tk.acc : tk.surf,
            border: i > 0 ? Border(left: BorderSide(color: tk.line)) : null,
          ),
          child: Text(e.value,
              style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: active ? tk.accInk : tk.mute)),
        ),
      );
      children.add(expand ? Expanded(child: cell) : cell);
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
      // Bordura deasupra celulelor (altfel fundalul lor o acoperă).
      foregroundDecoration: BoxDecoration(border: Border.all(color: tk.line), borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min, children: children),
    );
  }
}

/// Câmp de formular (44 px, radius 12, fundal `surf2`), cu etichetă, hint, contor, eroare.
class AppField extends StatelessWidget {
  const AppField({
    super.key,
    this.label,
    this.controller,
    this.hint,
    this.error,
    this.helper,
    this.counter,
    this.obscure = false,
    this.keyboardType,
    this.maxLength,
    this.maxLines = 1,
    this.minHeight = 44,
    this.onChanged,
    this.suffix,
    this.textInputAction,
    this.onSubmitted,
    this.autofillHints,
    this.fieldKey,
    this.enabled = true,
    this.fontSize = 15,
    this.fontWeight,
  });

  final String? label;
  final TextEditingController? controller;
  final String? hint;
  final String? error;
  final String? helper;
  final String? counter;
  final bool obscure;
  final TextInputType? keyboardType;
  final int? maxLength;
  final int maxLines;
  final double minHeight;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;
  final Key? fieldKey;
  final bool enabled;
  final double fontSize;
  final FontWeight? fontWeight;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final multi = maxLines > 1;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: error != null ? tk.danger : tk.line),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(label!, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: tk.ink)),
          const SizedBox(height: 6),
        ],
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: TextField(
            key: fieldKey,
            controller: controller,
            obscureText: obscure,
            keyboardType: multi ? TextInputType.multiline : keyboardType,
            maxLines: obscure ? 1 : maxLines,
            minLines: multi ? maxLines : 1,
            enabled: enabled,
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            textInputAction: textInputAction,
            autofillHints: autofillHints,
            maxLength: maxLength,
            buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
            style: TextStyle(fontSize: fontSize, color: tk.ink, fontWeight: fontWeight),
            decoration: InputDecoration(
              isDense: true,
              hintText: hint,
              hintStyle: TextStyle(color: tk.mute, fontSize: fontSize, fontWeight: FontWeight.w400),
              filled: true,
              fillColor: tk.surf2,
              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: multi ? 10 : (minHeight - fontSize * 1.35) / 2),
              border: border,
              enabledBorder: border,
              disabledBorder: border,
              focusedBorder: border.copyWith(borderSide: BorderSide(color: error != null ? tk.danger : tk.acc)),
              suffixIcon: suffix,
              suffixIconConstraints: const BoxConstraints(minHeight: 24, minWidth: 24),
            ),
          ),
        ),
        if (error != null || helper != null || counter != null) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  error ?? helper ?? '',
                  style: TextStyle(fontSize: 12, color: error != null ? tk.danger : tk.mute, fontWeight: error != null ? FontWeight.w500 : null),
                ),
              ),
              if (counter != null) Text(counter!, style: TextStyle(fontSize: 12, color: tk.mute)),
            ],
          ),
        ],
      ],
    );
  }
}

/// Avatar rotund cu inițiale (sau imagine).
class Avatar extends StatelessWidget {
  const Avatar({super.key, required this.name, this.url, this.size = 44, this.filled = false});
  final String name;
  final String? url;
  final double size;

  /// `true` → fundal accent (Cont); `false` → fundal `soft`.
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final text = Text(
      initials(name),
      style: TextStyle(
        fontSize: size * (filled ? 0.35 : 0.34),
        fontWeight: FontWeight.w700,
        color: filled ? tk.accInk : tk.acc,
      ),
    );
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: filled ? tk.acc : tk.soft, shape: BoxShape.circle),
      child: url == null || url!.isEmpty
          ? text
          : CachedNetworkImage(
              imageUrl: resolveAssetUrl(url!),
              width: size,
              height: size,
              fit: BoxFit.cover,
              placeholder: (_, _) => text,
              errorWidget: (_, _, _) => text,
            ),
    );
  }
}

/// Imagine de anunț cu placeholder colorat (`tints`), ca în design.
class ListingPhoto extends StatelessWidget {
  const ListingPhoto({
    super.key,
    this.url,
    this.localPath,
    required this.seed,
    this.radius = 0,
    this.width,
    this.height,
    this.label,
  });

  final String? url;
  final String? localPath;
  final int seed;
  final double radius;
  final double? width;
  final double? height;

  /// Text mono „foto · …” afișat pe placeholder.
  final String? label;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final tint = tk.tintFor(seed);
    final placeholder = Container(
      color: tint,
      alignment: Alignment.bottomLeft,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: label == null
          ? null
          : Text(label!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: tk.monoFontFamily, fontSize: 10, color: tk.mute)),
    );
    Widget child;
    if (localPath != null) {
      child = Image.file(File(localPath!), fit: BoxFit.cover, width: width, height: height,
          errorBuilder: (_, _, _) => placeholder);
    } else if (url != null && url!.isNotEmpty) {
      child = CachedNetworkImage(
        imageUrl: resolveAssetUrl(url!),
        fit: BoxFit.cover,
        width: width,
        height: height,
        fadeInDuration: const Duration(milliseconds: 150),
        placeholder: (_, _) => Container(color: tint),
        errorWidget: (_, _, _) => placeholder,
      );
    } else {
      child = placeholder;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(width: width, height: height, child: child),
    );
  }
}

/// Bloc skeleton cu pulsație (loading).
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 14, this.radius = 8});
  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(tk.surf2, tk.line, _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Rânduri skeleton pentru liste.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 5, this.thumb = const Size(104, 88)});
  final int count;
  final Size thumb;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Column(
      children: List.generate(
        count,
        (_) => Container(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Skeleton(width: thumb.width, height: thumb.height, radius: 12),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Skeleton(height: 14),
                    SizedBox(height: 8),
                    Skeleton(width: 90, height: 18),
                    SizedBox(height: 8),
                    Skeleton(width: 140, height: 11),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Grilă skeleton 2 coloane.
class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key, this.count = 4});
  final int count;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = (c.maxWidth - 10) / 2;
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: List.generate(
          count,
          (_) => SizedBox(
            width: w,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: w, height: w * 3 / 4, radius: 14),
                const SizedBox(height: 8),
                const Skeleton(height: 12),
                const SizedBox(height: 6),
                const Skeleton(width: 70, height: 16),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// Stare de eroare cu „Reîncearcă”.
class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, this.onRetry, this.compact = false});
  final Object error;
  final VoidCallback? onRetry;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final msg = errorMessage(error);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: compact ? 16 : 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!compact) ...[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: tk.surf2, borderRadius: BorderRadius.circular(16)),
              alignment: Alignment.center,
              child: SvgIcon(Ic.help, size: 24, color: tk.mute),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            compact ? msg : 'Nu am putut încărca datele',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: compact ? 13 : 15, fontWeight: FontWeight.w600, color: tk.ink),
          ),
          if (!compact) ...[
            const SizedBox(height: 4),
            Text(msg, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: tk.mute, height: 1.4)),
          ],
          if (onRetry != null) ...[
            const SizedBox(height: 14),
            SizedBox(width: 160, child: PillButton(label: 'Reîncearcă', height: 40, fontSize: 14, kind: PillKind.accentOutline, onTap: onRetry)),
          ],
        ],
      ),
    );
  }
}

/// Stare goală.
class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.title, this.subtitle, this.icon, this.action, this.onAction});
  final String title;
  final String? subtitle;
  final List<String>? icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: tk.soft, borderRadius: BorderRadius.circular(16)),
              alignment: Alignment.center,
              child: SvgIcon(icon!, size: 22, color: tk.acc, strokeWidth: 1.7),
            ),
            const SizedBox(height: 12),
          ],
          Text(title, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle!, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: tk.mute, height: 1.4)),
          ],
          if (action != null) ...[
            const SizedBox(height: 14),
            SizedBox(width: 200, child: PillButton(label: action!, height: 42, fontSize: 14, onTap: onAction)),
          ],
        ],
      ),
    );
  }
}

OverlayEntry? _toastEntry;

/// Toast în partea de sus (design: `top:54px`, fundal `ink`, text `surf`).
/// Erorile au fundal `danger`.
void showToast(BuildContext context, String message, {bool error = false}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  final tk = context.tk;
  _toastEntry?.remove();
  _toastEntry = null;
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => Positioned(
      top: MediaQuery.paddingOf(ctx).top + 7,
      left: 12,
      right: 12,
      child: _ToastBody(
        message: message,
        bg: error ? tk.danger : tk.ink,
        fg: error ? tk.onDanger : tk.surf,
        fontFamily: tk.fontFamily,
        onDone: () {
          if (_toastEntry == entry) {
            entry.remove();
            _toastEntry = null;
          }
        },
      ),
    ),
  );
  _toastEntry = entry;
  overlay.insert(entry);
}

/// Afișează mesajul unei erori API.
void showError(BuildContext context, Object error) => showToast(context, errorMessage(error), error: true);

class _ToastBody extends StatefulWidget {
  const _ToastBody({required this.message, required this.bg, required this.fg, required this.onDone, this.fontFamily});
  final String message;
  final Color bg;
  final Color fg;
  final String? fontFamily;
  final VoidCallback onDone;

  @override
  State<_ToastBody> createState() => _ToastBodyState();
}

class _ToastBodyState extends State<_ToastBody> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 180))..forward();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2400), () async {
      if (!mounted) return;
      await _c.reverse();
      widget.onDone();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _c,
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: widget.bg, borderRadius: BorderRadius.circular(14)),
          child: Text(widget.message,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: widget.fg, fontFamily: widget.fontFamily, height: 1.35)),
        ),
      ),
    );
  }
}

/// Bottom sheet în stilul designului: mâner 36×4, titlu 17/600, ×.
Future<T?> showSvSheet<T>(
  BuildContext context, {
  String? title,
  required Widget Function(BuildContext ctx) builder,
  bool scrollable = true,
}) {
  // Altfel, la închiderea sheet-ului focusul revine pe câmpul anterior și
  // tastatura reapare.
  FocusManager.instance.primaryFocus?.unfocus();
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    useSafeArea: true,
    builder: (ctx) {
      final tk = ctx.tk;
      final body = builder(ctx);
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Center(
              child: Container(width: 36, height: 4, decoration: BoxDecoration(color: tk.line, borderRadius: BorderRadius.circular(2))),
            ),
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(child: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: tk.ink))),
                    Tap(
                      onTap: () => Navigator.of(ctx).pop(),
                      semanticLabel: 'Închide',
                      child: SizedBox(width: 32, height: 32, child: Center(child: SvgIcon(Ic.close, size: 18, strokeWidth: 2, color: tk.ink))),
                    ),
                  ],
                ),
              ),
            Flexible(
              child: scrollable
                  ? SingleChildScrollView(padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPad(ctx) + 2), child: body)
                  : Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, bottomPad(ctx) + 2), child: body),
            ),
          ],
        ),
      );
    },
  );
}

/// Dialog de confirmare.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirm = 'Confirmă',
  bool danger = false,
}) async {
  final tk = context.tk;
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierColor: tk.scrim,
    builder: (ctx) => AlertDialog(
      title: Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: tk.ink)),
      content: message == null ? null : Text(message, style: TextStyle(fontSize: 14, color: tk.mute, height: 1.4)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text('Renunță', style: TextStyle(color: tk.mute, fontWeight: FontWeight.w600)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirm, style: TextStyle(color: danger ? tk.danger : tk.acc, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Antet de ecran secundar: înapoi + titlu (Profil vânzător, Anunțurile mele…).
class BackHeader extends StatelessWidget {
  const BackHeader({super.key, required this.title, this.onBack, this.trailing, this.bottom, this.titleSize = 16});
  final String title;
  final VoidCallback? onBack;
  final Widget? trailing;
  final Widget? bottom;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Container(
      padding: EdgeInsets.only(top: topInset(context)),
      decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 48,
            child: Row(
              children: [
                const SizedBox(width: 4),
                Tap(
                  onTap: onBack ?? () => Navigator.of(context).maybePop(),
                  semanticLabel: 'Înapoi',
                  child: SizedBox(width: 44, height: 44, child: Center(child: SvgIcon(Ic.back, size: 22, strokeWidth: 2, color: tk.ink))),
                ),
                Expanded(
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: titleSize, fontWeight: FontWeight.w600, color: tk.ink)),
                ),
                ?trailing,
                const SizedBox(width: 4),
              ],
            ),
          ),
          ?bottom,
        ],
      ),
    );
  }
}

/// Antet mare de tab (Salvate, Mesaje, Cont): 28/700/-0.8.
class LargeTitle extends StatelessWidget {
  const LargeTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: context.tk.ink));
}

/// Taburi sub antet („Anunțuri (3)” / „Căutări (3)”).
class UnderlineTabs extends StatelessWidget {
  const UnderlineTabs({super.key, required this.labels, required this.index, required this.onChanged, this.dots = const {}});
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  /// Indicii taburilor care primesc buline verzi (neread).
  final Set<int> dots;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: Tap(
              onTap: () => onChanged(i),
              child: Container(
                height: 42,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 2, color: i == index ? tk.acc : Colors.transparent))),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(labels[i], style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: i == index ? tk.acc : tk.mute)),
                    if (dots.contains(i)) ...[
                      const SizedBox(width: 6),
                      Container(width: 7, height: 7, decoration: BoxDecoration(color: tk.acc, shape: BoxShape.circle)),
                    ],
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Fundal cu blur pentru bare translucide.
class BlurBar extends StatelessWidget {
  const BlurBar({super.key, required this.child, required this.color});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: ColoredBox(color: color, child: child),
      ),
    );
  }
}

/// `Expanded` pentru conținutul de sub un antet propriu (care consumă deja
/// zona sigură de sus): elimină padding-ul automat de sus al listelor
/// (`ListView` fără `padding` adaugă altfel încă o dată înălțimea barei de stare).
class ExpandedBelowHeader extends StatelessWidget {
  const ExpandedBelowHeader({super.key, required this.child, this.flex = 1});
  final Widget child;
  final int flex;

  @override
  Widget build(BuildContext context) =>
      Expanded(flex: flex, child: MediaQuery.removePadding(context: context, removeTop: true, child: child));
}
