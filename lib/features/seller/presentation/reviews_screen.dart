import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/format/format.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../account/data/account_repository.dart';
import '../data/users_repository.dart';
import 'seller_screen.dart';

/// Lista completă de evaluări + „Lasă o evaluare” (dacă ai cumpărat de la vânzător).
class ReviewsScreen extends ConsumerStatefulWidget {
  const ReviewsScreen({super.key, required this.userId, this.openReview = false, this.listingId});
  final int userId;
  final bool openReview;
  final int? listingId;

  @override
  ConsumerState<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends ConsumerState<ReviewsScreen> {
  @override
  void initState() {
    super.initState();
    // Tranzacțiile pot fi noi (ex. vânzătorul tocmai a marcat anunțul vândut).
    Future.microtask(() => ref.invalidate(transactionsProvider));
    if (widget.openReview) WidgetsBinding.instance.addPostFrameCallback((_) => _write());
  }

  /// Tranzacțiile în care am cumpărat de la acest vânzător.
  /// (fără cele deja evaluate – backend-ul permite o evaluare per anunț).
  List<Transaction> _purchases() {
    final me = ref.read(currentUserIdProvider);
    if (me == null || me == widget.userId) return const [];
    final tx = ref.read(transactionsProvider).value ?? const <Transaction>[];
    final reviewed = {
      for (final r in ref.read(userReviewsProvider(widget.userId)).value?.items ?? const <Review>[])
        if (r.reviewer?.id == me && r.listingId != null) r.listingId!,
    };
    return tx.where((t) => t.role == 'buy' && t.otherUser?.id == widget.userId && !reviewed.contains(t.listing.id)).toList();
  }

  Future<void> _write() async {
    final purchases = _purchases();
    final listingId = widget.listingId ?? (purchases.isNotEmpty ? purchases.first.listing.id : null);
    final ok = await showSvSheet<bool>(
      context,
      title: 'Lasă o evaluare',
      builder: (_) => _ReviewForm(userId: widget.userId, listingId: listingId),
    );
    if (ok == true && mounted) {
      ref.invalidate(userReviewsProvider(widget.userId));
      ref.invalidate(userProvider(widget.userId));
      showToast(context, 'Mulțumim pentru evaluare!');
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final async = ref.watch(userReviewsProvider(widget.userId));
    final loggedIn = ref.watch(authControllerProvider.select((s) => s.isLoggedIn));
    if (loggedIn) ref.watch(transactionsProvider);
    final canReview = loggedIn && (_purchases().isNotEmpty || widget.listingId != null);
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        const BackHeader(title: 'Evaluări'),
        ExpandedBelowHeader(
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: () => ref.refresh(userReviewsProvider(widget.userId).future).catchError((_) => const ReviewsPage(items: [])),
            child: async.when(
              loading: () => ListView(children: const [Padding(padding: EdgeInsets.all(16), child: Section(padding: EdgeInsets.all(16), child: Skeleton(height: 80)))]),
              error: (e, _) => ListView(children: [ErrorView(error: e, onRetry: () => ref.invalidate(userReviewsProvider(widget.userId)))]),
              data: (page) => ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: [
                Section(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Text(page.total == 0 ? '★ –' : '★ ${fmtDecimal(page.average)}',
                        style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.8, color: tk.ink)),
                    const SizedBox(width: 12),
                    Text(plural(page.total, 'evaluare', 'evaluări'), style: TextStyle(fontSize: 14, color: tk.mute)),
                  ]),
                ),
                const SizedBox(height: 8),
                Section(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: page.items.isEmpty
                      ? EmptyView(icon: Ic.star, title: 'Încă nu are evaluări')
                      : Column(children: [for (final r in page.items) ReviewTile(review: r)]),
                ),
              ]),
            ),
          ),
        ),
        if (canReview)
          Container(
            padding: EdgeInsets.fromLTRB(12, 10, 12, bottomPad(context)),
            decoration: BoxDecoration(color: tk.surf, border: Border(top: BorderSide(color: tk.line))),
            child: PillButton(label: 'Lasă o evaluare', onTap: _write),
          ),
      ]),
    );
  }
}

class _ReviewForm extends ConsumerStatefulWidget {
  const _ReviewForm({required this.userId, this.listingId});
  final int userId;
  final int? listingId;

  @override
  ConsumerState<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends ConsumerState<_ReviewForm> {
  int _rating = 5;
  final _comment = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(usersRepositoryProvider).addReview(widget.userId, rating: _rating, comment: _comment.text.trim(), listingId: widget.listingId);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.field('comment') ?? e.field('rating') ?? e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (var i = 1; i <= 5; i++)
          Tap(
            onTap: () => setState(() => _rating = i),
            semanticLabel: '$i stele',
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: SvgIcon(Ic.star, size: 34, fill: i <= _rating, strokeWidth: 1.5, color: i <= _rating ? tk.acc : tk.line),
            ),
          ),
      ]),
      const SizedBox(height: 12),
      AppField(controller: _comment, hint: 'Cum a decurs tranzacția?', maxLines: 3, minHeight: 80, fontSize: 14),
      if (_error != null) ...[
        const SizedBox(height: 8),
        Text(_error!, style: TextStyle(fontSize: 12, color: tk.danger, fontWeight: FontWeight.w500)),
      ],
      const SizedBox(height: 14),
      PillButton(label: 'Trimite evaluarea', loading: _busy, onTap: _send),
    ]);
  }
}
