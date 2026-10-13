import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/tokens.dart';
import '../../../core/format/format.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../data/account_repository.dart';

class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final async = ref.watch(transactionsProvider);
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        const BackHeader(title: 'Istoric tranzacții'),
        ExpandedBelowHeader(
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: () => ref.refresh(transactionsProvider.future).catchError((_) => <Transaction>[]),
            child: async.when(
              loading: () => ListView(children: const [SkeletonList(count: 4, thumb: Size(52, 52))]),
              error: (e, _) => ListView(children: [ErrorView(error: e, onRetry: () => ref.invalidate(transactionsProvider))]),
              data: (items) => items.isEmpty
                  ? ListView(children: [
                      EmptyView(icon: Ic.clock, title: 'Nicio tranzacție încă', subtitle: 'Vânzările și cumpărările finalizate apar aici.'),
                    ])
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final t = items[i];
                        final sold = t.role == 'sell';
                        return Tap(
                          onTap: () => context.push('/listing/${t.listing.id}'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
                            child: Row(children: [
                              ListingPhoto(url: t.listing.coverUrl, seed: t.listing.id, radius: 12, width: 52, height: 52),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(t.listing.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: tk.ink)),
                                  const SizedBox(height: 2),
                                  Text(
                                    [
                                      sold ? 'Vândut${t.otherUser != null ? ' către ${t.otherUser!.name}' : ''}' : 'Cumpărat${t.otherUser != null ? ' de la ${t.otherUser!.name}' : ''}',
                                      if (t.createdAt != null) shortDate(t.createdAt!),
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, color: tk.mute),
                                  ),
                                  if (!sold && t.otherUser != null) ...[
                                    const SizedBox(height: 4),
                                    Tap(
                                      onTap: () => context.push('/seller/${t.otherUser!.id}/reviews?review=1&listing=${t.listing.id}'),
                                      child: Text('Lasă o evaluare', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tk.acc)),
                                    ),
                                  ],
                                ]),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${sold ? '+' : '−'}${t.amountLabel ?? fmtPrice(t.amount)}',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFeatures: tabular, color: sold ? tk.ok : tk.ink),
                              ),
                            ]),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ),
      ]),
    );
  }
}
