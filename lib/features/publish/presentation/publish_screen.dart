import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/tokens.dart';
import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/location/location_controller.dart';
import '../../../core/models/models.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../account/data/account_repository.dart';
import '../../home/data/catalog_repository.dart';
import '../../home/data/home_providers.dart';
import '../../listing/data/listing_providers.dart';
import '../../listing/data/listings_repository.dart';
import '../../listing/presentation/listing_screen.dart';
import 'captcha_screen.dart';
import 'pickers.dart';

const maxPhotos = 10;

/// Mesajul (în română) pentru o `PlatformException` a selectorului de imagini.
/// `settings` = permisiune refuzată → utilizatorul o poate activa din Setări.
({String message, bool settings}) photoAccessError(PlatformException e) => switch (e.code) {
      'camera_access_denied' => (message: 'Accesul la cameră a fost refuzat. Poți permite accesul din Setări.', settings: true),
      'photo_access_denied' => (message: 'Accesul la fotografii a fost refuzat. Poți permite accesul din Setări.', settings: true),
      'no_available_camera' => (message: 'Nu am găsit nicio cameră pe acest dispozitiv.', settings: false),
      _ => (message: 'Nu am putut accesa fotografiile. Încearcă din nou.', settings: false),
    };

/// Setările aplicației se pot deschide fără dependențe noi doar pe iOS
/// (`app-settings:`); pe Android acțiunea „Setări” lipsește.
bool get canOpenAppSettings => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

Future<void> openAppSettings() async {
  if (!canOpenAppSettings) return;
  try {
    await launchUrl(Uri.parse('app-settings:'));
  } catch (_) {}
}

/// O fotografie din formular: locală (de încărcat) sau deja pe server.
class _Photo {
  _Photo.local(this.file) : remote = null;
  _Photo.remote(this.remote) : file = null;
  final XFile? file;
  final ListingImage? remote;
}

class _SpecRow {
  _SpecRow([String k = '', String v = ''])
      : key = TextEditingController(text: k),
        value = TextEditingController(text: v);
  final TextEditingController key;
  final TextEditingController value;

  void dispose() {
    key.dispose();
    value.dispose();
  }
}

/// Ecranul „Anunț nou” / „Editează anunțul” (`publish?id=`).
class PublishScreen extends ConsumerStatefulWidget {
  const PublishScreen({super.key, this.editId});
  final int? editId;

  @override
  ConsumerState<PublishScreen> createState() => _PublishScreenState();
}

class _PublishScreenState extends ConsumerState<PublishScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _price = TextEditingController();
  final _scroll = ScrollController();
  final List<_Photo> _photos = [];
  final List<int> _removedImageIds = [];
  final List<_SpecRow> _specs = [];

  PickedCategory? _category;
  String _condition = 'used';
  bool _offers = true;
  PickedPlace? _place;
  String _status = 'draft';
  bool _everPublished = false;

  Map<String, String> _errors = {};
  bool _loading = false;
  Object? _loadError;
  bool _publishing = false;
  bool _savingDraft = false;

  /// Fotografia trasă în acest moment (long-press + drag) și poziția ei inițială.
  _Photo? _dragging;
  int _dragFrom = -1;

  bool get _isEdit => widget.editId != null;

  /// Anunț nou cu conținut nesalvat: ieșirea (× sau Back) cere confirmare.
  bool get _dirty => !_isEdit && (_title.text.isNotEmpty || _desc.text.isNotEmpty || _photos.isNotEmpty);

  /// Setat după confirmarea ieșirii, ca `PopScope` să lase ecranul să se închidă.
  bool _leaving = false;
  bool _confirming = false;

  /// Închide tastatura înainte de sheet-uri/navigare; altfel, la revenire,
  /// focusul rămas pe un câmp o redeschide.
  void _unfocus() => FocusManager.instance.primaryFocus?.unfocus();

  @override
  void initState() {
    super.initState();
    for (final c in [_title, _desc, _price]) {
      c.addListener(() => setState(() {}));
    }
    if (_isEdit) {
      _loadExisting();
    } else {
      final loc = ref.read(locationControllerProvider);
      final me = ref.read(authControllerProvider).user;
      if (!loc.isNationwide) {
        _place = PickedPlace(city: loc.city!, lat: loc.lat, lng: loc.lng);
      } else if (me?.city != null) {
        _place = PickedPlace(city: me!.city!, lat: me.lat, lng: me.lng);
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _price.dispose();
    _scroll.dispose();
    for (final s in _specs) {
      s.dispose();
    }
    super.dispose();
  }

  Future<void> _loadExisting() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final l = await ref.read(listingsRepositoryProvider).get(widget.editId!);
      final cats = await ref.read(categoriesProvider.future).catchError((_) => <Category>[]);
      if (!mounted) return;
      final path = l.category == null ? const <Category>[] : categoryPath(cats, l.category!.id);
      setState(() {
        _title.text = l.title;
        _desc.text = l.description;
        _price.text = l.price == l.price.roundToDouble() ? l.price.round().toString() : l.price.toString();
        _condition = l.condition;
        _offers = l.acceptsOffers;
        _status = l.status;
        _everPublished = l.publishedAt != null;
        if (l.category != null) {
          _category = PickedCategory(l.category!.id, path.isEmpty ? l.category!.name : path.map((c) => c.name).join(' › '));
        }
        _place = l.city.isEmpty ? null : PickedPlace(city: l.city, area: l.area, lat: l.lat, lng: l.lng);
        _photos
          ..clear()
          ..addAll(l.images.map(_Photo.remote));
        for (final s in _specs) {
          s.dispose();
        }
        _specs
          ..clear()
          ..addAll(l.specs.map((s) => _SpecRow(s.key, s.value)));
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = e;
        });
      }
    }
  }

  // ------------------------------------------------------------ progres

  double? get _priceValue => double.tryParse(_price.text.replaceAll(' ', '').replaceAll(',', '.'));

  int get _progress {
    var p = 0;
    if (_photos.isNotEmpty) p += 20;
    if (_title.text.trim().length >= 16) {
      p += 20;
    } else {
      p += (_title.text.trim().length / 16 * 20).round();
    }
    if (_category != null) p += 15;
    if (_priceValue != null) p += 15;
    if (_desc.text.trim().length >= 20) p += 20;
    if (_place != null) p += 10;
    return p.clamp(0, 100);
  }

  // ------------------------------------------------------------ fotografii

  Future<void> _addPhotos() async {
    final remaining = maxPhotos - _photos.length;
    if (remaining <= 0) {
      showToast(context, 'Poți adăuga maximum $maxPhotos fotografii.');
      return;
    }
    final tk = context.tk;
    _unfocus();
    final source = await showSvSheet<ImageSource>(
      context,
      title: 'Adaugă fotografii',
      builder: (ctx) => Column(children: [
        for (final (src, icon, label) in [
          (ImageSource.gallery, Ic.image, 'Alege din galerie'),
          (ImageSource.camera, Ic.camera, 'Fă o fotografie'),
        ])
          Tap(
            onTap: () => Navigator.of(ctx).pop(src),
            child: Container(
              height: 52,
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
              child: Row(children: [
                SvgIcon(icon, size: 20, color: tk.acc),
                const SizedBox(width: 12),
                Text(label, style: TextStyle(fontSize: 15, color: tk.ink)),
              ]),
            ),
          ),
      ]),
    );
    if (source == null) return;
    try {
      final picker = ImagePicker();
      final picked = <XFile>[];
      if (source == ImageSource.gallery) {
        picked.addAll(await picker.pickMultiImage(imageQuality: 85, maxWidth: 2000, maxHeight: 2000, limit: remaining > 1 ? remaining : null));
      } else {
        final f = await picker.pickImage(source: ImageSource.camera, imageQuality: 85, maxWidth: 2000, maxHeight: 2000);
        if (f != null) picked.add(f);
      }
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _photos.addAll(picked.take(remaining).map(_Photo.local));
        _errors.remove('images');
      });
      if (picked.length > remaining) showToast(context, 'Am păstrat primele $remaining fotografii (maximum $maxPhotos).');
    } on PlatformException catch (e) {
      if (mounted) _showPhotoError(e);
    }
  }

  void _showPhotoError(PlatformException e) {
    final err = photoAccessError(e);
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      showToast(context, err.message, error: true);
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(err.message),
        behavior: SnackBarBehavior.floating,
        action: err.settings && canOpenAppSettings ? SnackBarAction(label: 'Setări', onPressed: openAppSettings) : null,
      ));
  }

  void _removePhoto(int i) {
    setState(() {
      final p = _photos.removeAt(i);
      if (p.remote != null) _removedImageIds.add(p.remote!.id);
    });
  }

  void _makeCover(int i) {
    if (i <= 0 || i >= _photos.length) return;
    HapticFeedback.mediumImpact();
    setState(() => _photos.insert(0, _photos.removeAt(i)));
    showToast(context, 'Fotografia a devenit coperta anunțului.');
  }

  /// Mută fotografia `i` cu `delta` poziții (meniul pozei).
  void _shiftPhoto(int i, int delta) {
    final j = i + delta;
    if (i < 0 || j < 0 || i >= _photos.length || j >= _photos.length) return;
    HapticFeedback.selectionClick();
    setState(() => _photos.insert(j, _photos.removeAt(i)));
  }

  /// Reordonare live în timpul tragerii: fotografia trasă ia locul celei de sub deget.
  void _dragOver(_Photo dragged, _Photo target) {
    final from = _photos.indexOf(dragged);
    final to = _photos.indexOf(target);
    if (from < 0 || to < 0 || from == to) return;
    HapticFeedback.selectionClick();
    setState(() => _photos.insert(to, _photos.removeAt(from)));
  }

  void _dragStart(_Photo p) {
    HapticFeedback.mediumImpact();
    setState(() {
      _dragging = p;
      _dragFrom = _photos.indexOf(p);
    });
  }

  void _dragEnd() {
    final p = _dragging;
    final from = _dragFrom;
    setState(() {
      _dragging = null;
      _dragFrom = -1;
    });
    if (p != null && from != 0 && _photos.indexOf(p) == 0 && mounted) {
      showToast(context, 'Fotografia a devenit coperta anunțului.');
    }
  }

  /// Meniul unei fotografii (tap): copertă, mutare, eliminare.
  Future<void> _photoMenu(int i) async {
    final tk = context.tk;
    final last = _photos.length - 1;
    _unfocus();
    final action = await showSvSheet<String>(
      context,
      title: 'Fotografia ${i + 1} din ${_photos.length}',
      builder: (ctx) {
        Widget item(String key, String label, List<String> icon, {bool danger = false}) => Tap(
              onTap: () => Navigator.of(ctx).pop(key),
              child: Container(
                height: 52,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: tk.line))),
                child: Row(children: [
                  SvgIcon(icon, size: 20, color: danger ? tk.danger : tk.acc),
                  const SizedBox(width: 12),
                  Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, color: danger ? tk.danger : tk.ink))),
                ]),
              ),
            );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (i > 0) item('cover', 'Setează ca copertă', Ic.star),
          if (i > 0) item('left', 'Mută mai în față', Ic.back),
          if (i < last) item('right', 'Mută mai în spate', Ic.chevronRight),
          item('remove', 'Elimină fotografia', Ic.trash, danger: true),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('Sfat: ține apăsat pe o fotografie și trage-o ca să schimbi ordinea.',
                style: TextStyle(fontSize: 12, color: tk.mute)),
          ),
        ]);
      },
    );
    if (!mounted) return;
    switch (action) {
      case 'cover':
        _makeCover(i);
      case 'left':
        _shiftPhoto(i, -1);
      case 'right':
        _shiftPhoto(i, 1);
      case 'remove':
        _removePhoto(i);
    }
  }

  // ------------------------------------------------------------ validare

  Map<String, String> _validate({required bool draft}) {
    final e = <String, String>{};
    final t = _title.text.trim();
    if (t.length < 16) e['title'] = 'Titlul trebuie să aibă minim 16 caractere';
    if (t.length > 80) e['title'] = 'Titlul poate avea maximum 80 de caractere';
    if (draft) return e;
    if (_category == null) e['category_id'] = 'Alege o categorie';
    if (_priceValue == null || _priceValue! < 0) e['price'] = 'Introdu un preț valid';
    if (_desc.text.trim().length < 20) e['description'] = 'Descrierea trebuie să aibă minim 20 de caractere';
    if (_place == null) e['city'] = 'Alege orașul';
    return e;
  }

  Map<String, dynamic> _body({required String status}) => {
        'title': _title.text.trim(),
        'description': _desc.text.trim(),
        'category_id': _category?.id,
        'price': _priceValue ?? 0,
        'currency': 'RON',
        'condition': _condition,
        'accepts_offers': _offers,
        'city': _place?.city ?? '',
        'area': _place?.area,
        'lat': _place?.lat,
        'lng': _place?.lng,
        'specs': [
          for (final s in _specs)
            if (s.key.text.trim().isNotEmpty && s.value.text.trim().isNotEmpty) {'key': s.key.text.trim(), 'value': s.value.text.trim()},
        ],
        'status': status,
      }..removeWhere((k, v) => v == null);

  void _applyApiErrors(ApiException e) {
    if (e.fields.isNotEmpty) {
      setState(() => _errors = {..._errors, ...e.fields});
    }
    showError(context, e);
  }

  // ------------------------------------------------------------ acțiuni

  Future<void> _uploadPhotos(int listingId) async {
    final repo = ref.read(listingsRepositoryProvider);
    for (final id in _removedImageIds) {
      await repo.deleteImage(listingId, id);
    }
    _removedImageIds.clear();
    final local = _photos.where((p) => p.file != null).toList();
    var uploaded = <ListingImage>[];
    if (local.isNotEmpty) {
      uploaded = await repo.uploadImages(
        listingId,
        [for (final p in local) UploadFile(path: p.file!.path, filename: p.file!.name)],
      );
    }
    // Ordinea finală: cea din formular (prima = copertă). Fișierele noi se
    // încarcă deja în ordinea aleasă; la editare (sau când pozele noi se
    // amestecă printre cele existente) trimitem explicit ordinea completă.
    final hasRemote = _photos.any((p) => p.remote != null);
    if (_isEdit || hasRemote) {
      var u = 0;
      final ids = <int>[];
      for (final p in _photos) {
        if (p.remote != null) {
          ids.add(p.remote!.id);
        } else if (u < uploaded.length) {
          ids.add(uploaded[u++].id);
        }
      }
      if (ids.length > 1) await repo.reorderImages(listingId, ids);
    }
  }

  void _invalidateLists(int id) {
    ref.invalidate(myListingsProvider);
    ref.invalidate(listingProvider(id));
    ref.invalidate(recommendedProvider);
    ref.invalidate(nearbyProvider);
    ref.invalidate(meStatsProvider);
  }

  Future<void> _publish() async {
    FocusScope.of(context).unfocus();
    final errs = _validate(draft: false);
    setState(() => _errors = errs);
    if (errs.isNotEmpty) {
      showToast(context, errs.values.first, error: true);
      return;
    }
    setState(() => _publishing = true);
    try {
      final repo = ref.read(listingsRepositoryProvider);
      if (_isEdit) {
        // PUT păstrează statusul; o ciornă se activează apoi prin PATCH /status
        // (cu captcha la prima publicare – cerut înainte de orice modificare).
        String? token;
        if (_status == 'draft' && !_everPublished) {
          token = await requestCaptchaToken(context, ref);
          if (token == '') return; // utilizatorul a renunțat
        }
        await repo.update(widget.editId!, _body(status: _status));
        await _uploadPhotos(widget.editId!);
        if (_status == 'draft') await repo.setStatus(widget.editId!, 'active', captchaToken: token);
        _invalidateLists(widget.editId!);
        if (!mounted) return;
        showToast(context, _status == 'draft' ? 'Anunț publicat.' : 'Modificările au fost salvate.');
        // Editarea se deschide din anunț sau din „Anunțurile mele” (ambele se
        // reîmprospătează): revenim acolo în loc să dublăm ecranul anunțului.
        if (_status != 'draft' && context.canPop()) {
          context.pop();
        } else {
          context.pushReplacement('/listing/${widget.editId}');
        }
        return;
      }
      final token = await requestCaptchaToken(context, ref);
      if (token == '') return; // utilizatorul a renunțat
      final l = await repo.create({..._body(status: 'active'), 'captcha_token': ?token});
      var photoError = false;
      try {
        await _uploadPhotos(l.id);
      } on ApiException catch (e) {
        photoError = true;
        if (mounted) showToast(context, 'Anunțul a fost publicat, dar fotografiile nu s-au încărcat: ${e.message}', error: true);
      }
      _invalidateLists(l.id);
      if (!mounted) return;
      if (!photoError) showToast(context, 'Anunț publicat.');
      context.pushReplacement('/listing/${l.id}');
    } on ApiException catch (e) {
      if (mounted) _applyApiErrors(e);
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  Future<void> _saveDraft() async {
    FocusScope.of(context).unfocus();
    final errs = _validate(draft: true);
    setState(() => _errors = errs);
    if (errs.isNotEmpty) {
      showToast(context, errs.values.first, error: true);
      return;
    }
    setState(() => _savingDraft = true);
    try {
      final repo = ref.read(listingsRepositoryProvider);
      final l = _isEdit ? await repo.update(widget.editId!, _body(status: 'draft')) : await repo.create(_body(status: 'draft'));
      final id = _isEdit ? widget.editId! : l.id;
      await _uploadPhotos(id);
      _invalidateLists(id);
      if (!mounted) return;
      showToast(context, 'Ciorna a fost salvată.');
      context.pushReplacement('/my-listings?status=draft');
    } on ApiException catch (e) {
      if (mounted) _applyApiErrors(e);
    } finally {
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  void _preview() {
    _unfocus();
    final me = ref.read(authControllerProvider).user;
    final l = Listing(
      id: widget.editId ?? 0,
      title: _title.text.trim().isEmpty ? 'Titlul anunțului' : _title.text.trim(),
      description: _desc.text.trim().isEmpty ? 'Descrierea anunțului.' : _desc.text.trim(),
      price: _priceValue ?? 0,
      condition: _condition,
      acceptsOffers: _offers,
      status: 'active',
      category: _category == null ? null : CategoryRef(id: _category!.id, name: _category!.label.split(' › ').last),
      city: _place?.city ?? '',
      area: _place?.area,
      lat: _place?.lat,
      lng: _place?.lng,
      publishedAt: DateTime.now(),
      images: [
        for (var i = 0; i < _photos.length; i++)
          _photos[i].remote ?? ListingImage(id: -i - 1, url: '', localPath: _photos[i].file!.path),
      ],
      specs: [
        for (final s in _specs)
          if (s.key.text.trim().isNotEmpty) ListingSpec(key: s.key.text.trim(), value: s.value.text.trim()),
      ],
      seller: me,
    );
    context.push('/listing/preview', extra: ListingPreview(l));
  }

  /// × sau Back (hardware / gest): cere confirmare dacă formularul are conținut.
  Future<void> _close() async {
    if (_confirming) return;
    _unfocus();
    if (_dirty) {
      _confirming = true;
      final ok = await confirmDialog(context, title: 'Renunți la anunț?', message: 'Modificările nesalvate se vor pierde.', confirm: 'Renunță', danger: true);
      _confirming = false;
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    setState(() => _leaving = true);
    context.canPop() ? context.pop() : context.go('/');
  }

  // ------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final pct = _progress;
    return PopScope(
      canPop: _leaving || !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        backgroundColor: tk.bg,
        body: Column(children: [
          Container(
            padding: EdgeInsets.fromLTRB(4, topInset(context), 4, 0),
            decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
            child: Column(children: [
              SizedBox(
                height: 48,
                child: Row(children: [
                  Tap(
                    onTap: _close,
                    semanticLabel: 'Închide',
                    child: SizedBox(width: 44, height: 44, child: Center(child: SvgIcon(Ic.close, size: 20, strokeWidth: 2, color: tk.ink))),
                  ),
                  Expanded(
                    child: Text(_isEdit ? 'Editează anunțul' : 'Anunț nou',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: tk.ink)),
                  ),
                  if (!_isEdit || _status == 'draft')
                    Tap(
                      onTap: _savingDraft || _publishing ? null : _saveDraft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: _savingDraft
                            ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: tk.acc))
                            : Text('Salvează ciorna', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.acc)),
                      ),
                    ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 10),
                child: Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(value: pct / 100, minHeight: 4, backgroundColor: tk.surf2, color: tk.acc),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('$pct% completat', style: TextStyle(fontSize: 12, color: tk.mute, fontWeight: FontWeight.w500)),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: _loading
                ? ListView(padding: const EdgeInsets.symmetric(vertical: 8), children: const [
                    Section(padding: EdgeInsets.all(16), child: Skeleton(height: 80)),
                    SizedBox(height: 8),
                    Section(padding: EdgeInsets.all(16), child: Column(children: [Skeleton(height: 44), SizedBox(height: 12), Skeleton(height: 44)])),
                  ])
                : _loadError != null
                    ? Center(child: ErrorView(error: _loadError!, onRetry: _loadExisting))
                    : _form(context),
          ),
          Container(
            padding: EdgeInsets.fromLTRB(12, 10, 12, bottomPad(context)),
            decoration: BoxDecoration(color: tk.surf, border: Border(top: BorderSide(color: tk.line))),
            child: Row(children: [
              Expanded(child: PillButton(label: 'Previzualizează', kind: PillKind.outline, onTap: _loading ? null : _preview)),
              const SizedBox(width: 8),
              Expanded(
                child: PillButton(
                  label: _isEdit && _status != 'draft' ? 'Salvează' : 'Publică',
                  loading: _publishing,
                  onTap: _loading || _savingDraft ? null : _publish,
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _form(BuildContext context) {
    final tk = context.tk;
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        // Fotografii
        Section(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Fotografii', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
              Text('${_photos.length} / $maxPhotos', style: TextStyle(fontSize: 12, color: tk.mute)),
            ]),
            const SizedBox(height: 10),
            LayoutBuilder(builder: (context, c) {
              final size = (c.maxWidth - 3 * 8) / 4;
              final tiles = <Widget>[
                if (_photos.length < maxPhotos) _addTile(size),
                for (var i = 0; i < _photos.length; i++) _photoTile(i, size),
              ];
              while (tiles.length < 4) {
                tiles.add(Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(color: tk.surf2, borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.line)),
                ));
              }
              return Wrap(spacing: 8, runSpacing: 8, children: tiles);
            }),
            const SizedBox(height: 10),
            Text(
              _photos.length > 1
                  ? 'Prima fotografie devine coperta anunțului. Ține apăsat și trage ca să schimbi ordinea; atinge o poză pentru mai multe opțiuni.'
                  : 'Prima fotografie devine coperta anunțului.',
              style: TextStyle(fontSize: 12, color: _errors['images'] != null ? tk.danger : tk.mute),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        // Detalii
        Section(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Detalii', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
            const SizedBox(height: 12),
            AppField(
              label: 'Titlu *',
              controller: _title,
              hint: 'ex: Bicicletă de oraș Pegas, cadru 52',
              maxLength: 80,
              helper: 'Minim 16 caractere',
              counter: '${_title.text.length} / 80',
              error: _errors['title'],
              onChanged: (_) => _errors.remove('title'),
            ),
            const SizedBox(height: 12),
            Text('Categorie *', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: tk.ink)),
            const SizedBox(height: 6),
            Tap(
              onTap: () async {
                _unfocus();
                final c = await showCategoryPicker(context);
                if (c != null) {
                  setState(() {
                    _category = c;
                    _errors.remove('category_id');
                  });
                }
              },
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: tk.surf2,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _errors['category_id'] != null ? tk.danger : tk.line),
                ),
                child: Row(children: [
                  Expanded(
                    child: Text(_category?.label ?? 'Alege categoria',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, color: _category == null ? tk.mute : tk.ink)),
                  ),
                  SvgIcon(Ic.chevronDown, size: 16, strokeWidth: 2, color: tk.mute),
                ]),
              ),
            ),
            if (_errors['category_id'] != null) ...[
              const SizedBox(height: 6),
              Text(_errors['category_id']!, style: TextStyle(fontSize: 12, color: tk.danger, fontWeight: FontWeight.w500)),
            ],
            const SizedBox(height: 12),
            Text('Stare *', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: tk.ink)),
            const SizedBox(height: 6),
            Segmented<String>(
              options: conditionLabels,
              selected: _condition,
              onSelect: (v) => setState(() => _condition = v),
            ),
            if (_errors['condition'] != null) ...[
              const SizedBox(height: 6),
              Text(_errors['condition']!, style: TextStyle(fontSize: 12, color: tk.danger)),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        // Preț
        Section(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Preț', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
            const SizedBox(height: 10),
            AppField(
              controller: _price,
              hint: '0',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              fontSize: 16,
              fontWeight: FontWeight.w600,
              error: _errors['price'],
              onChanged: (_) => _errors.remove('price'),
              suffix: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: Text('lei', style: TextStyle(fontWeight: FontWeight.w600, color: tk.mute, fontSize: 14)),
              ),
            ),
            const SizedBox(height: 10),
            Tap(
              onTap: () => setState(() => _offers = !_offers),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Accept oferte în chat', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: tk.ink)),
                      const SizedBox(height: 2),
                      Text('Cumpărătorii pot propune un preț', style: TextStyle(fontSize: 12, color: tk.mute)),
                    ]),
                  ),
                  SvSwitch(value: _offers, onChanged: (v) => setState(() => _offers = v)),
                ]),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        // Descriere
        Section(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Descriere *', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
            const SizedBox(height: 8),
            AppField(
              controller: _desc,
              hint: 'Stare, dimensiuni, accesorii incluse, motivul vânzării.',
              maxLines: 4,
              minHeight: 96,
              fontSize: 14,
              error: _errors['description'],
              helper: _desc.text.trim().length < 20 ? 'Minim 20 de caractere' : null,
              counter: '${_desc.text.trim().length}',
              onChanged: (_) => _errors.remove('description'),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        // Locație
        Section(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Tap(
            onTap: () async {
              _unfocus();
              final p = await showPlacePicker(context, _place);
              if (p != null) {
                setState(() {
                  _place = p;
                  _errors.remove('city');
                });
              }
            },
            child: Row(children: [
              SvgIcon(Ic.pin, size: 20, color: _errors['city'] != null ? tk.danger : tk.mute),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    _place == null ? 'Alege locația *' : [if (_place!.area != null) _place!.area!, _place!.city].join(', '),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: _errors['city'] != null ? tk.danger : tk.ink),
                  ),
                  const SizedBox(height: 1),
                  Text(_errors['city'] ?? 'Pe hartă se afișează doar zona',
                      style: TextStyle(fontSize: 12, color: _errors['city'] != null ? tk.danger : tk.mute)),
                ]),
              ),
              Text('Schimbă', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.acc)),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        // Specificații
        Section(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionHeader('Specificații', action: 'Adaugă rând', onAction: () => setState(() => _specs.add(_SpecRow()))),
            const SizedBox(height: 4),
            Text('ex: Marcă → Pegas, Mărime cadru → 52 cm', style: TextStyle(fontSize: 12, color: tk.mute)),
            for (var i = 0; i < _specs.length; i++) ...[
              const SizedBox(height: 8),
              Row(children: [
                Expanded(flex: 4, child: AppField(controller: _specs[i].key, hint: 'Caracteristică', fontSize: 14)),
                const SizedBox(width: 8),
                Expanded(flex: 5, child: AppField(controller: _specs[i].value, hint: 'Valoare', fontSize: 14)),
                Tap(
                  onTap: () => setState(() => _specs.removeAt(i).dispose()),
                  semanticLabel: 'Șterge rândul',
                  child: SizedBox(width: 36, height: 44, child: Center(child: SvgIcon(Ic.close, size: 16, strokeWidth: 2, color: tk.mute))),
                ),
              ]),
            ],
            if (_specs.isEmpty) ...[
              const SizedBox(height: 10),
              Tap(
                onTap: () => setState(() => _specs.add(_SpecRow())),
                child: Container(
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: tk.line)),
                  child: Text('+ Adaugă o specificație', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.ink)),
                ),
              ),
            ],
          ]),
        ),
      ],
    );
  }

  Widget _addTile(double size) {
    final tk = context.tk;
    return Tap(
      onTap: _addPhotos,
      semanticLabel: 'Adaugă fotografii',
      child: CustomPaint(
        foregroundPainter: _DashedRRect(color: tk.acc, radius: 12),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: tk.soft, borderRadius: BorderRadius.circular(12)),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SvgIcon(Ic.plus, size: 20, strokeWidth: 2, color: tk.acc),
            const SizedBox(height: 2),
            Text('Adaugă', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: tk.acc)),
          ]),
        ),
      ),
    );
  }

  Widget _photoTile(int i, double size) {
    final tk = context.tk;
    final p = _photos[i];
    final id = p.remote?.id.toString() ?? p.file!.path;
    final dragging = identical(_dragging, p);
    return DragTarget<_Photo>(
      key: ObjectKey(p),
      onWillAcceptWithDetails: (d) {
        if (!identical(d.data, p)) _dragOver(d.data, p);
        return true;
      },
      onAcceptWithDetails: (_) {},
      builder: (context, candidates, _) => LongPressDraggable<_Photo>(
        data: p,
        delay: const Duration(milliseconds: 350),
        hapticFeedbackOnStart: false,
        maxSimultaneousDrags: _dragging == null || dragging ? 1 : 0,
        onDragStarted: () => _dragStart(p),
        onDragEnd: (_) => _dragEnd(),
        feedbackOffset: Offset.zero,
        dragAnchorStrategy: childDragAnchorStrategy,
        feedback: _DragFeedback(
          size: size,
          child: _photoContent(p, i, size, cover: _photos.indexOf(p) == 0, showRemove: false),
        ),
        childWhenDragging: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            foregroundPainter: _DashedRRect(color: tk.acc, radius: 12),
            child: Container(decoration: BoxDecoration(color: tk.soft, borderRadius: BorderRadius.circular(12))),
          ),
        ),
        child: Semantics(
          label: i == 0 ? 'Fotografia ${i + 1}, copertă' : 'Fotografia ${i + 1}',
          hint: 'Ține apăsat și trage pentru a schimba ordinea',
          child: GestureDetector(
            key: ValueKey('photo-$id'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _photoMenu(_photos.indexOf(p)),
            child: _photoContent(p, i, size, cover: i == 0, showRemove: true),
          ),
        ),
      ),
    );
  }

  Widget _photoContent(_Photo p, int i, double size, {required bool cover, required bool showRemove}) {
    final tk = context.tk;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(children: [
        Positioned.fill(child: ListingPhoto(url: p.remote?.url, localPath: p.file?.path, seed: p.remote?.id ?? i, radius: 12)),
        if (cover)
          Positioned(
            left: 4,
            bottom: 4,
            child: Tag('Copertă', bg: tk.surf, fg: tk.ink, fontSize: 10, padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1)),
          ),
        if (showRemove)
          Positioned(
            top: 4,
            right: 4,
            child: Tap(
              onTap: () => _removePhoto(_photos.indexOf(p)),
              semanticLabel: 'Elimină fotografia',
              child: Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: tk.photoBadgeBg, shape: BoxShape.circle),
                child: SvgIcon(Ic.close, size: 12, strokeWidth: 2.4, color: tk.photoBadgeFg),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Fotografia „ridicată” în timpul tragerii: ușor mărită, cu umbră.
class _DragFeedback extends StatelessWidget {
  const _DragFeedback({required this.size, required this.child});
  final double size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 1.1),
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOut,
      builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          boxShadow: [BoxShadow(color: tk.shadow.withValues(alpha: tk.isDark ? 0.5 : 0.28), blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Opacity(opacity: 0.95, child: child),
      ),
    );
  }
}

/// Bordură întreruptă (1.5 px) pentru „Adaugă”.
class _DashedRRect extends CustomPainter {
  _DashedRRect({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(0.75));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 4), paint);
        d += 7;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedRRect old) => old.color != color;
}
