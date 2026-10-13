import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tokens.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../chat/data/chat_repository.dart';
import '../data/listings_repository.dart';

/// Rezultatul alegerii: `buyerId == null` → vândut în afara aplicației.
class SoldChoice {
  const SoldChoice(this.buyerId);
  final int? buyerId;
}

/// Alege cumpărătorul dintre conversațiile anunțului și marchează anunțul vândut.
/// Întoarce `true` dacă statusul a fost schimbat.
Future<bool> markListingSold(BuildContext context, WidgetRef ref, Listing listing) async {
  final choice = await showSvSheet<SoldChoice>(
    context,
    title: 'Marchează vândut',
    builder: (_) => _SoldSheet(listingId: listing.id),
  );
  if (choice == null || !context.mounted) return false;
  try {
    await ref.read(listingsRepositoryProvider).setStatus(listing.id, 'sold', buyerId: choice.buyerId);
    ref.invalidate(conversationsProvider);
    if (context.mounted) showToast(context, 'Anunț marcat ca vândut.');
    return true;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return false;
  }
}

class _SoldSheet extends ConsumerWidget {
  const _SoldSheet({required this.listingId});
  final int listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final convs = ref.watch(conversationsProvider);
    Widget row(String title, String? subtitle, int? buyerId, {String? avatarName}) => Tap(
          onTap: () => Navigator.of(context).pop(SoldChoice(buyerId)),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
            child: Row(children: [
              if (avatarName != null)
                Avatar(name: avatarName, size: 36)
              else
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: tk.surf2, shape: BoxShape.circle),
                  child: SvgIcon(Ic.tag, size: 16, color: tk.mute),
                ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: tk.ink)),
                  if (subtitle != null) Text(subtitle, style: TextStyle(fontSize: 12, color: tk.mute)),
                ]),
              ),
              SvgIcon(Ic.chevronRight, size: 14, strokeWidth: 2, color: tk.mute),
            ]),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Cui ai vândut? Cumpărătorul îți va putea lăsa o evaluare.', style: TextStyle(fontSize: 13, color: tk.mute, height: 1.4)),
      const SizedBox(height: 8),
      convs.when(
        loading: () => const SkeletonList(count: 2, thumb: Size(36, 36)),
        error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(conversationsProvider)),
        data: (list) {
          final buyers = list.where((c) => c.listing.id == listingId && c.isSeller && c.otherUser != null).toList();
          return Column(children: [
            for (final c in buyers)
              row(
                c.otherUser!.name,
                c.lastOffer?.status == 'accepted' ? 'Ofertă acceptată · ${c.lastOffer!.amountLabel ?? ''}' : 'Conversație',
                c.otherUser!.id,
                avatarName: c.otherUser!.name,
              ),
            row('Vândut în afara aplicației', 'Fără cumpărător asociat', null),
          ]);
        },
      ),
    ]);
  }
}
