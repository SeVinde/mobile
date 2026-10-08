import 'package:flutter/material.dart';

import '../../../../app/tokens.dart';
import '../../../../core/format/format.dart';
import '../../../../core/models/models.dart';
import '../../../../core/ui/svg_icon.dart';
import '../../../../core/ui/widgets.dart';

/// Eticheta prețului: `price_label` din API sau formatare locală.
String priceLabelOf(Listing l) => l.priceLabel ?? fmtPrice(l.price, currency: l.currency);

/// `Gheorgheni · 1,2 km · azi, 10:24`
String listingMeta(Listing l, {DateTime? now}) {
  final parts = <String>[
    (l.area != null && l.area!.isNotEmpty) ? l.area! : l.city,
    if (l.distanceKm != null) fmtKm(l.distanceKm!),
    if (l.when != null) relativeTime(l.when!, now: now),
  ].where((s) => s.isNotEmpty).toList();
  return parts.join(' · ');
}

/// Butonul-inimă rotund (30 px, fundal `surf`) de pe carduri.
class HeartButton extends StatelessWidget {
  const HeartButton({super.key, required this.active, this.onTap, this.size = 30, this.iconSize = 16, this.filledBg = true});
  final bool active;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final bool filledBg;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Tap(
      onTap: onTap,
      semanticLabel: active ? 'Elimină din salvate' : 'Salvează anunțul',
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: filledBg ? BoxDecoration(color: tk.surf, shape: BoxShape.circle) : null,
        child: SvgIcon(Ic.heart, size: iconSize, fill: active, strokeWidth: 2, color: active ? tk.acc : tk.mute),
      ),
    );
  }
}

/// Card de anunț în grilă (Acasă „Recomandate pentru tine”, Rezultate grilă).
class ListingGridCard extends StatelessWidget {
  const ListingGridCard({
    super.key,
    required this.listing,
    this.favorite = false,
    this.onTap,
    this.onToggleFav,
    this.compact = false,
    this.now,
  });

  final Listing listing;
  final bool favorite;
  final VoidCallback? onTap;
  final VoidCallback? onToggleFav;

  /// Varianta din Rezultate (preț 16, fără inimă).
  final bool compact;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final l = listing;
    return Tap(
      onTap: onTap,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: tk.surf,
          border: Border.all(color: tk.line),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ListingPhoto(url: l.coverUrl, seed: l.id, label: 'foto · ${l.category?.name.toLowerCase() ?? 'anunț'}'),
                  if (!compact && onToggleFav != null)
                    Positioned(top: 6, right: 6, child: HeartButton(active: favorite, onTap: onToggleFav)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 34,
                    child: Text(l.title,
                        maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, height: 1.3, color: tk.ink)),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    priceLabelOf(l),
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: compact ? 16 : 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: compact ? 0 : -0.3,
                      fontFeatures: tabular,
                      color: tk.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(listingMeta(l, now: now),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: tk.mute)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rând de anunț în lista de rezultate (imagine 104×88).
class ListingRow extends StatelessWidget {
  const ListingRow({super.key, required this.listing, this.favorite = false, this.onTap, this.onToggleFav});
  final Listing listing;
  final bool favorite;
  final VoidCallback? onTap;
  final VoidCallback? onToggleFav;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final l = listing;
    return Tap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 104,
                height: 88,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ListingPhoto(url: l.coverUrl, seed: l.id, radius: 12),
                    if (l.isPromoted)
                      Positioned(
                        left: 4,
                        top: 4,
                        child: Tag('Recomandat', bg: tk.surf, fg: tk.mute, fontSize: 10, padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1)),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(l.title,
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, height: 1.3, color: tk.ink)),
                        ),
                        const SizedBox(width: 8),
                        Transform.translate(
                          offset: const Offset(4, -4),
                          child: HeartButton(active: favorite, onTap: onToggleFav, size: 28, iconSize: 18, filledBg: false),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(priceLabelOf(l),
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: -0.3, fontFeatures: tabular, color: tk.ink)),
                    const SizedBox(height: 3),
                    Wrap(spacing: 4, runSpacing: 4, children: [
                      Tag(l.conditionLabel, bg: tk.surf2, fg: tk.ink, weight: FontWeight.w500),
                      if (l.acceptsOffers) const Tag('Acceptă oferte'),
                    ]),
                    const Spacer(),
                    const SizedBox(height: 3),
                    Text(listingMeta(l), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: tk.mute)),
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

/// Rând compact (profil vânzător, card hartă): imagine 72×60.
class CompactListingRow extends StatelessWidget {
  const CompactListingRow({super.key, required this.listing, this.onTap, this.trailing, this.padding, this.status});
  final Listing listing;
  final VoidCallback? onTap;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;
  final Widget? status;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final l = listing;
    return Tap(
      onTap: onTap,
      child: Padding(
        padding: padding ?? const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            ListingPhoto(url: l.coverUrl, seed: l.id, radius: 12, width: 72, height: 60),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: tk.ink)),
                  const SizedBox(height: 2),
                  Row(children: [
                    Text(priceLabelOf(l), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFeatures: tabular, color: tk.ink)),
                    if (status != null) ...[const SizedBox(width: 8), status!],
                  ]),
                  const SizedBox(height: 2),
                  Text(listingMeta(l), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: tk.mute)),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Eticheta colorată a statusului unui anunț propriu.
class ListingStatusTag extends StatelessWidget {
  const ListingStatusTag(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final label = listingStatusLabels[status] ?? status;
    final (bg, fg) = switch (status) {
      'active' => (tk.okSoft, tk.ok),
      'reserved' || 'pending' => (tk.soft, tk.acc),
      'sold' => (tk.surf2, tk.ink),
      'removed' || 'expired' => (tk.surf2, tk.danger),
      _ => (tk.surf2, tk.mute),
    };
    return Tag(label, bg: bg, fg: fg);
  }
}

/// Grilă pe 2 coloane construită din rânduri (fără înălțimi fixe → fără overflow).
class TwoColumnGrid extends StatelessWidget {
  const TwoColumnGrid({super.key, required this.itemCount, required this.itemBuilder, this.spacing = 10});
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < itemCount; i += 2) {
      if (i > 0) rows.add(SizedBox(height: spacing));
      rows.add(gridRow(context, i, itemCount, itemBuilder, spacing));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

/// Un rând al grilei (folosit și de `ListView.builder` în Rezultate).
Widget gridRow(BuildContext context, int first, int count, IndexedWidgetBuilder builder, double spacing) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: builder(context, first)),
        SizedBox(width: spacing),
        Expanded(child: first + 1 < count ? builder(context, first + 1) : const SizedBox()),
      ],
    );
