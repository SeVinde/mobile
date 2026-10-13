import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_guard.dart';
import '../../../core/format/format.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../listing/presentation/listing_screen.dart';
import '../../listing/presentation/widgets/listing_cards.dart';
import '../data/users_repository.dart';
import 'block_actions.dart';

/// `★★★★☆`
String stars(int n) => '★' * n.clamp(0, 5) + '☆' * (5 - n.clamp(0, 5));

class SellerScreen extends ConsumerWidget {
  const SellerScreen({super.key, required this.id});
  final int id;

  /// Meniul ···: Blochează / Deblochează, Raportează.
  Future<void> _menu(BuildContext context, WidgetRef ref, User u) async {
    if (!requireAuth(context, ref)) return;
    final tk = context.tk;
    var blocked = false;
    try {
      blocked = (await ref.read(blockedUsersProvider.future)).any((b) => b.id == u.id);
    } catch (_) {}
    if (!context.mounted) return;
    final action = await showSvSheet<String>(
      context,
      builder: (ctx) {
        Widget item(String key, String label, List<String> icon, {bool danger = false}) => Tap(
              onTap: () => Navigator.of(ctx).pop(key),
              child: Container(
                height: 52,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
                child: Row(children: [
                  SvgIcon(icon, size: 20, color: danger ? tk.danger : tk.mute),
                  const SizedBox(width: 12),
                  Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, color: danger ? tk.danger : tk.ink))),
                ]),
              ),
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          blocked ? item('unblock', 'Deblochează utilizatorul', Ic.lock) : item('block', 'Blochează utilizatorul', Ic.lock, danger: true),
          item('report', 'Raportează utilizatorul', Ic.flag, danger: true),
        ]);
      },
    );
    if (!context.mounted) return;
    switch (action) {
      case 'block':
        await blockUserFlow(context, ref, u);
      case 'unblock':
        await unblockUserFlow(context, ref, u);
      case 'report':
        await showUserReportSheet(context, u.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final user = ref.watch(userProvider(id));
    final listings = ref.watch(userListingsProvider(id));
    final reviews = ref.watch(userReviewsProvider(id));

    return Scaffold(
      backgroundColor: tk.bg,
      body: RefreshIndicator(
        color: tk.acc,
        edgeOffset: topInset(context),
        onRefresh: () async {
          ref.invalidate(userListingsProvider(id));
          ref.invalidate(userReviewsProvider(id));
          await ref.refresh(userProvider(id).future).catchError((_) => const User(id: 0, name: ''));
        },
        child: ListView(
          padding: EdgeInsets.only(bottom: 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Container(
              padding: EdgeInsets.only(top: topInset(context), bottom: 16),
              decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  height: 44,
                  child: Row(children: [
                    const SizedBox(width: 4),
                    Tap(
                      onTap: () => context.canPop() ? context.pop() : context.go('/'),
                      semanticLabel: 'Înapoi',
                      child: SizedBox(width: 44, height: 44, child: Center(child: SvgIcon(Ic.back, size: 22, strokeWidth: 2, color: tk.ink))),
                    ),
                    Expanded(child: Text('Profil vânzător', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: tk.ink))),
                    if (ref.watch(currentUserIdProvider) != id && user.hasValue)
                      Tap(
                        onTap: () => _menu(context, ref, user.requireValue),
                        semanticLabel: 'Mai multe opțiuni',
                        child: SizedBox(width: 44, height: 44, child: Center(child: SvgIcon(Ic.moreDots, size: 22, strokeWidth: 2.4, color: tk.ink))),
                      ),
                    const SizedBox(width: 4),
                  ]),
                ),
                const SizedBox(height: 12),
                user.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      Skeleton(width: 60, height: 60, radius: 30),
                      SizedBox(width: 14),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Skeleton(width: 140, height: 18), SizedBox(height: 8), Skeleton(width: 100, height: 12)])),
                    ]),
                  ),
                  error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(userProvider(id))),
                  data: (u) {
                    final resp = responseLabels(u.stats.responseTimeLabel);
                    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(children: [
                          Avatar(name: u.name, url: u.avatarUrl, size: 60),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(u.name, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: tk.ink)),
                              const SizedBox(height: 3),
                              Text(
                                [if (u.city != null) u.city!, if (u.createdAt != null) 'din ${u.createdAt!.year}'].join(' · '),
                                style: TextStyle(fontSize: 13, color: tk.mute),
                              ),
                              const SizedBox(height: 3),
                              VerifiedLine(user: u),
                            ]),
                          ),
                        ]),
                      ),
                      if (u.bio != null && u.bio!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          child: Text(u.bio!, style: TextStyle(fontSize: 14, height: 1.45, color: tk.ink)),
                        ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: StatGrid(valueSize: 16, cells: [
                          ('★ ${u.stats.reviewsCount == 0 ? '–' : fmtDecimal(u.stats.rating)}', '${u.stats.reviewsCount} evaluări'),
                          ('${u.stats.sold}', u.stats.sold == 1 ? 'vânzare' : 'vânzări'),
                          (resp.short, 'timp răspuns'),
                        ]),
                      ),
                    ]);
                  },
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Section(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SectionHeader('Evaluări recente', action: 'Toate', onAction: () => context.push('/seller/$id/reviews')),
                const SizedBox(height: 8),
                reviews.when(
                  loading: () => const Column(children: [Skeleton(height: 12), SizedBox(height: 8), Skeleton(height: 12)]),
                  error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(userReviewsProvider(id))),
                  data: (page) => page.items.isEmpty
                      ? Container(
                          padding: const EdgeInsets.only(top: 8),
                          decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
                          child: Text('Încă nu are evaluări.', style: TextStyle(fontSize: 14, color: tk.mute)),
                        )
                      : Column(children: [for (final r in page.items.take(2)) ReviewTile(review: r)]),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Section(
              child: listings.when(
                loading: () => const Padding(padding: EdgeInsets.all(16), child: SkeletonList(count: 2, thumb: Size(72, 60))),
                error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(userListingsProvider(id))),
                data: (page) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Text('Anunțuri active (${page.total})', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
                  ),
                  if (page.items.isEmpty)
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
                      child: Text('Niciun anunț activ momentan.', style: TextStyle(fontSize: 14, color: tk.mute)),
                    ),
                  for (final l in page.items)
                    Container(
                      decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
                      child: CompactListingRow(listing: l, onTap: () => context.push('/listing/${l.id}')),
                    ),
                ]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// O evaluare: „Mihai D. · august 2026 ★★★★★” + comentariu.
class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review});
  final Review review;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final r = review;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
              [r.reviewer?.name ?? 'Utilizator', if (r.createdAt != null) monthYear(r.createdAt!)].join(' · '),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tk.ink),
            ),
          ),
          Text(stars(r.rating), style: TextStyle(fontSize: 12, color: tk.mute)),
        ]),
        if (r.listingTitle != null) ...[
          const SizedBox(height: 2),
          Text(r.listingTitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: tk.mute)),
        ],
        if (r.comment.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(r.comment, style: TextStyle(fontSize: 14, height: 1.45, color: tk.ink)),
        ],
      ]),
    );
  }
}
