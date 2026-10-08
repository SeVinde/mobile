import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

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

  bool get _isEdit => widget.editId != null;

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
      if (mounted) showToast(context, 'Nu am putut accesa fotografiile: ${e.message ?? e.code}', error: true);
    }
  }

  void _removePhoto(int i) {
    setState(() {
      final p = _photos.removeAt(i);
      if (p.remote != null) _removedImageIds.add(p.remote!.id);
    });
  }

  void _makeCover(int i) {
    if (i == 0) return;
    HapticFeedback.mediumImpact();
    setState(() => _photos.insert(0, _photos.removeAt(i)));
    showToast(context, 'Fotografia a devenit coperta anunțului.');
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
    // Ordinea finală: cea din formular (prima = copertă).
    final hasRemote = _photos.any((p) => p.remote != null);
    if (hasRemote && uploaded.isNotEmpty || (hasRemote && _isEdit)) {
      var u = 0;
      final ids = <int>[];
      for (final p in _photos) {
        if (p.remote != null) {
          ids.add(p.remote!.id);
        } else if (u < uploaded.length) {
          ids.add(uploaded[u++].id);
        }
      }
      if (ids.isNotEmpty) await repo.reorderImages(listingId, ids);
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

  Future<void> _close() async {
    final dirty = _title.text.isNotEmpty || _desc.text.isNotEmpty || _photos.isNotEmpty;
    if (dirty && !_isEdit) {
      final ok = await confirmDialog(context, title: 'Renunți la anunț?', message: 'Modificările nesalvate se vor pierde.', confirm: 'Renunță', danger: true);
      if (!ok || !mounted) return;
    }
    if (mounted) context.canPop() ? context.pop() : context.go('/');
  }

  // ------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final pct = _progress;
    return Scaffold(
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
              _photos.length > 1 ? 'Prima fotografie devine coperta anunțului. Ține apăsat pe o poză ca s-o faci copertă.' : 'Prima fotografie devine coperta anunțului.',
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
    return GestureDetector(
      onLongPress: () => _makeCover(i),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(children: [
          Positioned.fill(child: ListingPhoto(url: p.remote?.url, localPath: p.file?.path, seed: i, radius: 12)),
          if (i == 0)
            Positioned(
              left: 4,
              bottom: 4,
              child: Tag('Copertă', bg: tk.surf, fg: tk.ink, fontSize: 10, padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1)),
            ),
          Positioned(
            top: 4,
            right: 4,
            child: Tap(
              onTap: () => _removePhoto(i),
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
