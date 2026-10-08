import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../app/config.dart';
import '../../app/tokens.dart';
import '../ui/widgets.dart';

/// Strat de tile-uri OpenStreetMap (cu User-Agent-ul aplicației).
TileLayer osmTiles() => TileLayer(urlTemplate: osmTileUrl, userAgentPackageName: appPackageName, maxZoom: 19);

/// Atribuirea obligatorie OSM.
Widget osmAttribution(BuildContext context, {Alignment alignment = Alignment.bottomRight}) => SimpleAttributionWidget(
      alignment: alignment,
      source: Text('OpenStreetMap', style: TextStyle(fontSize: 10, color: context.tk.ink)),
      backgroundColor: context.tk.surf.withValues(alpha: 0.8),
    );

/// Pastilă cu prețul pe hartă (albă; verde când e selectată).
class PricePin extends StatelessWidget {
  const PricePin({super.key, required this.label, this.selected = false, this.small = false, this.onTap});
  final String label;
  final bool selected;

  /// Varianta din harta mică de pe Acasă (11 px, fără umbră).
  final bool small;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return GestureDetector(
      onTap: onTap,
      child: Center(
        child: Container(
          padding: small ? const EdgeInsets.symmetric(horizontal: 7, vertical: 3) : const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: selected ? tk.acc : tk.surf,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? tk.acc : tk.line),
            boxShadow: small ? null : tk.pinShadow,
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: small ? 11 : 12,
              fontWeight: small ? FontWeight.w600 : FontWeight.w700,
              color: selected ? tk.accInk : tk.ink,
              fontFeatures: tabular,
            ),
          ),
        ),
      ),
    );
  }
}

/// Punctul „tu ești aici” (verde cu inel `soft`).
class MeDot extends StatelessWidget {
  const MeDot({super.key, this.size = 12, this.ring = 6});
  final double size;
  final double ring;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: tk.acc,
          shape: BoxShape.circle,
          border: Border.all(color: tk.surf, width: 2),
          boxShadow: [BoxShadow(color: tk.soft, spreadRadius: ring)],
        ),
      ),
    );
  }
}

/// Lățimea estimată a unei pastile de preț (pentru `Marker.width`).
double pinWidth(String label, {bool small = false}) => label.length * (small ? 6.6 : 7.4) + (small ? 18 : 22);

Marker meMarker(LatLng p, {double size = 12, double ring = 6}) =>
    Marker(point: p, width: size + ring * 2 + 4, height: size + ring * 2 + 4, child: MeDot(size: size, ring: ring));
