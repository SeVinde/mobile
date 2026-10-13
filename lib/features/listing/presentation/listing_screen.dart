import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:share_plus/share_plus.dart';

import '../../../app/tokens.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_guard.dart';
import '../../../core/format/format.dart';
import '../../../core/map/map_widgets.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../account/data/account_repository.dart';
import '../../chat/data/chat_repository.dart';
import '../../chat/presentation/offer_sheet.dart';
import '../../favorites/presentation/fav_helpers.dart';
import '../data/listing_providers.dart';
import '../data/listings_repository.dart';
import 'mark_sold_sheet.dart';
import 'report_sheet.dart';
import 'widgets/listing_cards.dart';
import '../../publish/presentation/captcha_screen.dart';

/// Datele pentru „Previzualizează” din ecranul Publică.
class ListingPreview {
  const ListingPreview(this.listing);
  final Listing listing;
}

class ListingScreen extends ConsumerWidget {
  const ListingScreen({super.key, required this.id}) : preview = null;
  const ListingScreen.preview({super.key, required this.preview}) : id = 0;

  final int id;
  final ListingPreview? preview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    if (preview != null) return _ListingView(listing: preview!.listing, preview: true);
    final async = ref.watch(listingProvider(id));
    return async.when(
      loading: () => const _ListingSkeleton(),
      error: (e, _) => Scaffold(
        backgroundColor: tk.bg,
        body: Column(children: [
          BackHeader(title: 'Anunț'),
          Expanded(child: Center(child: ErrorView(error: e, onRetry: () => ref.invalidate(listingProvider(id))))),
        ]),
      ),
      data: (l) => _ListingView(listing: l),
    );
  }
}

class _ListingSkeleton extends StatelessWidget {
  const _ListingSkeleton();

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Scaffold(
      backgroundColor: tk.bg,
      body: ListView(padding: EdgeInsets.zero, children: [
        const Skeleton(height: 300, radius: 0),
        Container(
          color: tk.surf,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Skeleton(width: 140, height: 30),
            SizedBox(height: 10),
            Skeleton(height: 16),
            SizedBox(height: 8),
            Skeleton(width: 200, height: 12),
          ]),
        ),
        const SizedBox(height: 8),
        const Section(padding: EdgeInsets.all(16), child: Column(children: [Skeleton(), SizedBox(height: 10), Skeleton(), SizedBox(height: 10), Skeleton()])),
      ]),
    );
  }
}

class _ListingView extends ConsumerStatefulWidget {
  const _ListingView({required this.listing, this.preview = false});
  final Listing listing;
  final bool preview;

  @override
  ConsumerState<_ListingView> createState() => _ListingViewState();
}

class _ListingViewState extends ConsumerState<_ListingView> {
  int _page = 0;
  bool _busy = false;

  /// Opacitatea fâșiei de sub bara de status (0 cât timp se vede galeria).
  final _scrim = ValueNotifier<double>(0);

  /// Înălțimea galeriei din capul paginii.
  static const _galleryHeight = 300.0;

  void _updateScrim(double offset) {
    const fade = 48.0;
    final end = _galleryHeight - topInset(context);
    _scrim.value = ((offset - (end - fade)) / fade).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _scrim.dispose();
    super.dispose();
  }

  Listing get l => widget.listing;

  bool get _isMine {
    final me = ref.read(authControllerProvider).user;
    return me != null && l.seller?.id == me.id;
  }

  Future<void> _share() async {
    final text = '${l.title} – ${priceLabelOf(l)}\nPe SeVinde · ID ${l.ref.isEmpty ? l.id : l.ref}';
    try {
      await SharePlus.instance.share(ShareParams(text: text, subject: l.title));
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) showToast(context, 'Textul anunțului a fost copiat.');
    }
  }

  void _phone() {
    final loggedIn = ref.read(authControllerProvider).isLoggedIn;
    if (!loggedIn) {
      showToast(context, 'Numărul se afișează după autentificare.');
      return;
    }
    final phone = l.seller?.phone;
    if (phone == null || phone.isEmpty) {
      showToast(context, 'Vânzătorul nu a adăugat un număr de telefon. Scrie-i un mesaj.');
      return;
    }
    final tk = context.tk;
    showSvSheet<void>(
      context,
      title: l.seller?.name ?? 'Telefon',
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(phone, textAlign: TextAlign.center, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, fontFeatures: tabular, color: tk.ink)),
        const SizedBox(height: 6),
        Text('Spune-i că ai văzut anunțul pe SeVinde.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: tk.mute)),
        const SizedBox(height: 16),
        PillButton(
          label: 'Copiază numărul',
          onTap: () {
            Clipboard.setData(ClipboardData(text: phone));
            Navigator.of(ctx).pop();
            showToast(context, 'Număr copiat.');
          },
        ),
      ]),
    );
  }

  Future<void> _message() async {
    if (!requireAuth(context, ref)) return;
    setState(() => _busy = true);
    try {
      final c = await ref.read(chatRepositoryProvider).open(l.id);
      ref.invalidate(conversationsProvider);
      if (mounted) context.push('/conv/${c.id}');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _offer() async {
    if (!requireAuth(context, ref)) return;
    final amount = await showOfferSheet(context, askPrice: l.price, currency: l.currency);
    if (amount == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final repo = ref.read(chatRepositoryProvider);
      final c = await repo.open(l.id);
      await repo.makeOffer(c.id, amount);
      ref.invalidate(conversationsProvider);
      if (!mounted) return;
      showToast(context, 'Ofertă trimisă · ${fmtPrice(amount, currency: l.currency)}');
      context.push('/conv/${c.id}');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context,
        title: 'Ștergi anunțul?', message: 'Anunțul nu va mai fi vizibil. Acțiunea nu poate fi anulată.', confirm: 'Șterge', danger: true);
    if (!ok || !mounted) return;
    try {
      await ref.read(listingsRepositoryProvider).delete(l.id);
      ref.invalidate(myListingsProvider);
      ref.invalidate(meStatsProvider);
      if (!mounted) return;
      showToast(context, 'Anunț șters.');
      context.canPop() ? context.pop() : context.go('/');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _sold() async {
    if (await markListingSold(context, ref, l)) {
      ref.invalidate(listingProvider(l.id));
      ref.invalidate(myListingsProvider);
      ref.invalidate(meStatsProvider);
    }
  }

  Future<void> _reactivate() async {
    try {
      String? token;
      if (needsCaptchaToActivate(l)) {
        token = await requestCaptchaToken(context, ref);
        if (token == '') return;
      }
      await ref.read(listingsRepositoryProvider).setStatus(l.id, 'active', captchaToken: token);
      ref.invalidate(listingProvider(l.id));
      ref.invalidate(myListingsProvider);
      if (mounted) showToast(context, 'Anunțul este din nou activ.');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final fav = watchIsFav(ref, l);
    final mine = !widget.preview && _isMine;
    final seller = l.seller;
    final resp = responseLabels(seller?.stats.responseTimeLabel);
    final images = l.images;
    final where = [if (l.area != null && l.area!.isNotEmpty) l.area!, if (l.city.isNotEmpty) l.city].join(', ');

    return Scaffold(
      backgroundColor: tk.bg,
      body: Stack(children: [
        NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.depth == 0 && n.metrics.axis == Axis.vertical) _updateScrim(n.metrics.pixels);
            return false;
          },
          child: RefreshIndicator(
            color: tk.acc,
            onRefresh: () async {
              if (!widget.preview) await ref.refresh(listingProvider(l.id).future).catchError((_) => l);
            },
            child: ListView(
              padding: EdgeInsets.only(bottom: 96 + MediaQuery.paddingOf(context).bottom),
              children: [
                // Galerie
                SizedBox(
                  height: _galleryHeight,
                  child: Stack(children: [
                    Positioned.fill(
                      child: images.isEmpty
                          ? ListingPhoto(seed: l.id, label: null)
                          : PageView.builder(
                              itemCount: images.length,
                              onPageChanged: (i) => setState(() => _page = i),
                              itemBuilder: (_, i) => GestureDetector(
                                onTap: () => _openGallery(context, images, i),
                                child: ListingPhoto(url: images[i].url, localPath: images[i].localPath, seed: l.id + i),
                              ),
                            ),
                    ),
                    if (images.isEmpty)
                      Positioned(
                        left: 16,
                        bottom: 14,
                        child: Text('foto · fără imagini', style: TextStyle(fontFamily: tk.monoFontFamily, fontSize: 11, color: tk.mute)),
                      ),
                    Positioned(
                      top: topInset(context) + 3,
                      left: 12,
                      right: 12,
                      child: Row(children: [
                        _RoundBtn(icon: Ic.back, size: 20, stroke: 2, label: 'Înapoi', onTap: () => context.canPop() ? context.pop() : context.go('/')),
                        const Spacer(),
                        if (!widget.preview) ...[
                          _RoundBtn(icon: Ic.share, size: 18, label: 'Distribuie', onTap: _share),
                          const SizedBox(width: 8),
                          _RoundBtn(
                            icon: Ic.heart,
                            size: 18,
                            stroke: 2,
                            fill: fav,
                            color: fav ? tk.acc : tk.mute,
                            label: fav ? 'Elimină din salvate' : 'Salvează',
                            onTap: () => toggleFav(context, ref, l),
                          ),
                        ],
                      ]),
                    ),
                    if (images.isNotEmpty)
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: tk.photoBadgeBg, borderRadius: BorderRadius.circular(8)),
                          child: Text('${_page + 1} / ${images.length}',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tk.photoBadgeFg)),
                        ),
                      ),
                  ]),
                ),
                // Preț, titlu, locație
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                  decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (l.status != 'active' && !widget.preview) ...[
                      ListingStatusTag(l.status),
                      const SizedBox(height: 6),
                    ],
                    Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
                      Text(priceLabelOf(l),
                          style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700, fontFeatures: tabular, letterSpacing: -1, color: tk.ink)),
                      if (l.acceptsOffers)
                        Tag('Acceptă oferte', fontSize: 12, radius: 8, padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2)),
                    ]),
                    const SizedBox(height: 6),
                    Text(l.title, style: TextStyle(fontSize: 17, height: 1.35, fontWeight: FontWeight.w500, color: tk.ink)),
                    const SizedBox(height: 6),
                    Row(children: [
                      SvgIcon(Ic.pin, size: 14, color: tk.mute),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          [where, if (l.distanceKm != null) fmtKm(l.distanceKm!)].where((s) => s.isNotEmpty).join(' · '),
                          style: TextStyle(fontSize: 13, color: tk.mute),
                        ),
                      ),
                    ]),
                    const SizedBox(height: 6),
                    Text(
                      [
                        if (l.when != null) 'Publicat ${relativeTime(l.when!)}',
                        if (!widget.preview) '${fmtNumber(l.viewsCount)} vizualizări',
                      ].join(' · '),
                      style: TextStyle(fontSize: 12, color: tk.mute),
                    ),
                  ]),
                ),
                const SizedBox(height: 8),
                // Specificații
                Section(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Text('Specificații', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
                    ),
                    for (final s in [...l.specs, ListingSpec(key: 'Stare', value: l.conditionLabel)])
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(s.key, style: TextStyle(fontSize: 14, color: tk.mute)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(s.value, textAlign: TextAlign.right, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: tk.ink)),
                          ),
                        ]),
                      ),
                    if (l.category != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
                        child: Row(children: [
                          Text('Categorie', style: TextStyle(fontSize: 14, color: tk.mute)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(l.category!.name,
                                textAlign: TextAlign.right, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: tk.ink)),
                          ),
                        ]),
                      ),
                  ]),
                ),
                const SizedBox(height: 8),
                // Descriere
                Section(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Descriere', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
                    const SizedBox(height: 6),
                    Text(l.description, style: TextStyle(fontSize: 14, height: 1.55, color: tk.ink)),
                  ]),
                ),
                const SizedBox(height: 8),
                // Vânzător
                if (seller != null) ...[
                  Section(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Text('Vânzător', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Avatar(name: seller.name, url: seller.avatarUrl, size: 44),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(seller.name, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: tk.ink)),
                            const SizedBox(height: 2),
                            VerifiedLine(user: seller),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      StatGrid(cells: [
                        ('★ ${seller.stats.reviewsCount == 0 ? '–' : fmtDecimal(seller.stats.rating)}', '${seller.stats.reviewsCount} evaluări'),
                        ('${seller.stats.sold}', seller.stats.sold == 1 ? 'vânzare' : 'vânzări'),
                        (resp.short, 'timp răspuns'),
                      ]),
                      const SizedBox(height: 12),
                      Tap(
                        onTap: widget.preview ? null : () => context.push('/seller/${seller.id}'),
                        child: Container(
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.line)),
                          child: Text('Vezi profilul și alte anunțuri', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.ink)),
                        ),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                ],
                // Locație
                Section(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      Text('Locație', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
                      Text('zonă aproximativă', style: TextStyle(fontSize: 12, color: tk.mute)),
                    ]),
                    const SizedBox(height: 10),
                    ApproxAreaMap(lat: l.lat, lng: l.lng, label: where),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Flexible(
                      child: Text('ID ${l.ref.isEmpty ? 'SV-${l.id}' : l.ref}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: tk.monoFontFamily, fontSize: 12, color: tk.mute)),
                    ),
                    if (!mine && !widget.preview) const SizedBox(width: 12),
                    if (!mine && !widget.preview)
                      Tap(
                        onTap: () {
                          if (requireAuth(context, ref)) showReportSheet(context, l.id);
                        },
                        child: Text('Raportează anunțul',
                            style: TextStyle(fontSize: 12, color: tk.mute, decoration: TextDecoration.underline, decorationColor: tk.mute)),
                      ),
                  ]),
                ),
              ],
            ),
          ),
        ),
        // Android edge-to-edge: după ce galeria iese din ecran, zona de status
        // primește fundal (pe iOS nu se desenează nimic).
        StatusBarScrim(color: tk.surf, opacity: _scrim),
        Positioned(left: 0, right: 0, bottom: 0, child: _bottomBar(context, mine)),
      ]),
    );
  }

  Widget _bottomBar(BuildContext context, bool mine) {
    final tk = context.tk;
    Widget bar(List<Widget> children) => Container(
          padding: EdgeInsets.fromLTRB(12, 10, 12, bottomPad(context)),
          decoration: BoxDecoration(color: tk.surf, border: Border(top: BorderSide(color: tk.line))),
          child: Row(children: children),
        );
    if (widget.preview) {
      return bar([
        Expanded(
          child: Text('Previzualizare – așa va arăta anunțul tău.', style: TextStyle(fontSize: 13, color: tk.mute, fontWeight: FontWeight.w500)),
        ),
        const SizedBox(width: 8),
        SizedBox(width: 150, child: PillButton(label: 'Înapoi la editare', height: 44, fontSize: 14, onTap: () => context.pop())),
      ]);
    }
    if (mine) {
      final sold = l.status == 'sold';
      return bar([
        _SquareBtn(icon: Ic.trash, color: tk.danger, label: 'Șterge', onTap: _delete),
        const SizedBox(width: 8),
        Expanded(flex: 9, child: PillButton(label: 'Editează', kind: PillKind.outline, onTap: () => context.push('/publish?id=${l.id}'))),
        const SizedBox(width: 8),
        Expanded(
          flex: 12,
          child: sold || l.status == 'draft'
              ? PillButton(label: sold ? 'Vândut' : 'Publică', onTap: sold ? null : _reactivate)
              : PillButton(label: 'Marchează vândut', onTap: _sold),
        ),
      ]);
    }
    return bar([
      _SquareBtn(icon: Ic.phone, color: tk.ink, label: 'Telefon', onTap: _phone),
      const SizedBox(width: 8),
      Expanded(
        flex: 10,
        child: PillButton(label: 'Mesaj', kind: l.acceptsOffers ? PillKind.accentOutline : PillKind.primary, loading: _busy && !l.acceptsOffers, onTap: _message),
      ),
      if (l.acceptsOffers) ...[
        const SizedBox(width: 8),
        Expanded(flex: 12, child: PillButton(label: 'Fă o ofertă', loading: _busy, onTap: _offer)),
      ],
    ]);
  }

  void _openGallery(BuildContext context, List<ListingImage> images, int start) {
    final tk = context.tk;
    Navigator.of(context, rootNavigator: true).push(PageRouteBuilder<void>(
      opaque: false,
      barrierColor: tk.photoBadgeBg,
      pageBuilder: (ctx, _, _) => _Gallery(images: images, start: start, seed: l.id),
    ));
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.images, required this.start, required this.seed});
  final List<ListingImage> images;
  final int start;
  final int seed;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  late int _i = widget.start;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Scaffold(
      backgroundColor: tk.isDark ? tk.bg : tk.ink,
      body: Stack(children: [
        PageView.builder(
          controller: PageController(initialPage: widget.start),
          itemCount: widget.images.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) => InteractiveViewer(
            child: Center(
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: ListingPhoto(url: widget.images[i].url, localPath: widget.images[i].localPath, seed: widget.seed + i),
              ),
            ),
          ),
        ),
        Positioned(
          top: topInset(context) + 6,
          left: 12,
          child: _RoundBtn(icon: Ic.close, size: 18, stroke: 2, label: 'Închide', onTap: () => Navigator.of(context).pop()),
        ),
        Positioned(
          top: topInset(context) + 16,
          right: 16,
          child: Text('${_i + 1} / ${widget.images.length}', style: TextStyle(color: tk.photoBadgeFg, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, required this.onTap, required this.label, this.size = 18, this.stroke = 1.8, this.fill = false, this.color});
  final List<String> icon;
  final VoidCallback onTap;
  final String label;
  final double size;
  final double stroke;
  final bool fill;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: tk.surf, shape: BoxShape.circle, boxShadow: tk.floatShadow),
        child: SvgIcon(icon, size: size, strokeWidth: stroke, fill: fill, color: color ?? tk.ink),
      ),
    );
  }
}

class _SquareBtn extends StatelessWidget {
  const _SquareBtn({required this.icon, required this.onTap, required this.label, required this.color});
  final List<String> icon;
  final VoidCallback onTap;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Tap(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: tk.line)),
        child: SvgIcon(icon, size: 20, color: color),
      ),
    );
  }
}

/// „Telefon și e-mail verificate” (sau doar ce e verificat).
class VerifiedLine extends StatelessWidget {
  const VerifiedLine({super.key, required this.user});
  final User user;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final label = switch ((user.phoneVerified, user.emailVerified)) {
      (true, true) => 'Telefon și e-mail verificate',
      (true, false) => 'Telefon verificat',
      (false, true) => 'E-mail verificat',
      _ => null,
    };
    if (label == null) return Text('Neverificat', style: TextStyle(fontSize: 12, color: tk.mute));
    return Row(mainAxisSize: MainAxisSize.min, children: [
      SvgIcon(Ic.check, size: 13, strokeWidth: 2.4, color: tk.ok),
      const SizedBox(width: 4),
      Flexible(
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: tk.ok, fontWeight: FontWeight.w500)),
      ),
    ]);
  }
}

/// Grila de statistici cu borduri (vânzător / cont).
class StatGrid extends StatelessWidget {
  const StatGrid({super.key, required this.cells, this.valueSize = 15});
  final List<(String, String)> cells;
  final double valueSize;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Container(
      decoration: BoxDecoration(border: Border.all(color: tk.line), borderRadius: BorderRadius.circular(12)),
      child: IntrinsicHeight(
        child: Row(children: [
          for (var i = 0; i < cells.length; i++)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(border: i > 0 ? Border(left: BorderSide(color: tk.line)) : null),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(cells[i].$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: valueSize, fontWeight: FontWeight.w700, color: tk.ink)),
                  const SizedBox(height: 1),
                  Text(cells[i].$2, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: tk.mute)),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Hartă cu cerc verde semitransparent (~500 m) în loc de pin exact.
class ApproxAreaMap extends StatelessWidget {
  const ApproxAreaMap({super.key, this.lat, this.lng, this.label = '', this.height = 120});
  final double? lat;
  final double? lng;
  final String label;
  final double height;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final has = lat != null && lng != null;
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: tk.map, borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.line)),
      child: !has
          ? Center(child: Text(label.isEmpty ? 'Locație nespecificată' : label, style: TextStyle(fontSize: 13, color: tk.mute)))
          : Stack(children: [
              IgnorePointer(
                child: FlutterMap(
                  options: MapOptions(
                    initialCenter: LatLng(lat!, lng!),
                    initialZoom: 13.6,
                    backgroundColor: tk.map,
                    interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                  ),
                  children: [
                    osmTiles(),
                    CircleLayer(circles: [
                      CircleMarker(
                        point: LatLng(lat!, lng!),
                        radius: 500,
                        useRadiusInMeter: true,
                        color: tk.acc.withValues(alpha: 0.18),
                        borderColor: tk.acc,
                        borderStrokeWidth: 2,
                      ),
                    ]),
                  ],
                ),
              ),
              Positioned(right: 4, bottom: 2, child: Text('© OpenStreetMap', style: TextStyle(fontSize: 9, color: tk.mute))),
            ]),
    );
  }
}
