import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../app/tokens.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/auth/auth_repository.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../listing/presentation/listing_screen.dart';
import '../../publish/presentation/pickers.dart';
import 'email_verify_card.dart';

/// Date personale (PATCH /auth/me, avatar) + schimbarea parolei.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final user = ref.read(authControllerProvider).user;
  late final _name = TextEditingController(text: user?.name ?? '');
  late final _phone = TextEditingController(text: user?.phone ?? '');
  late final _bio = TextEditingController(text: user?.bio ?? '');
  late PickedPlace? _place = user?.city == null ? null : PickedPlace(city: user!.city!, lat: user!.lat, lng: user!.lng);
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();

  Map<String, String> _errors = {};
  Map<String, String> _pwErrors = {};
  bool _saving = false;
  bool _savingPw = false;
  bool _uploading = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _bio, _current, _next, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final e = <String, String>{};
    if (_name.text.trim().length < 2) e['name'] = 'Introdu numele';
    setState(() => _errors = e);
    if (e.isNotEmpty) return;
    setState(() => _saving = true);
    try {
      final u = await ref.read(authRepositoryProvider).updateMe({
        'name': _name.text.trim(),
        'phone': _phone.text.trim(),
        'bio': _bio.text.trim(),
        if (_place != null) 'city': _place!.city,
        if (_place?.lat != null) 'lat': _place!.lat,
        if (_place?.lng != null) 'lng': _place!.lng,
      });
      ref.read(authControllerProvider.notifier).updateUser(u);
      if (mounted) showToast(context, 'Datele au fost salvate.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errors = e.fields);
      showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changePassword() async {
    FocusScope.of(context).unfocus();
    final e = <String, String>{};
    if (_current.text.isEmpty) e['current_password'] = 'Introdu parola actuală';
    if (_next.text.length < 8) e['new_password'] = 'Parola nouă trebuie să aibă minim 8 caractere';
    if (_confirm.text != _next.text) e['confirm'] = 'Parolele nu coincid';
    setState(() => _pwErrors = e);
    if (e.isNotEmpty) return;
    setState(() => _savingPw = true);
    try {
      await ref.read(authRepositoryProvider).changePassword(current: _current.text, next: _next.text);
      _current.clear();
      _next.clear();
      _confirm.clear();
      if (mounted) showToast(context, 'Parola a fost schimbată.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _pwErrors = e.fields);
      showError(context, e);
    } finally {
      if (mounted) setState(() => _savingPw = false);
    }
  }

  Future<void> _avatar() async {
    try {
      final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 800, maxHeight: 800, imageQuality: 85);
      if (f == null) return;
      setState(() => _uploading = true);
      await ref.read(authRepositoryProvider).uploadAvatar(f.path);
      await ref.read(authControllerProvider.notifier).refreshMe();
      if (mounted) showToast(context, 'Fotografia de profil a fost actualizată.');
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } on PlatformException catch (e) {
      if (mounted) showToast(context, 'Nu am putut accesa galeria: ${e.message ?? e.code}', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    final u = ref.watch(authControllerProvider).user;
    if (u == null) return const Scaffold(body: SizedBox());
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        const BackHeader(title: 'Date personale și securitate'),
        ExpandedBelowHeader(
          child: ListView(
            padding: EdgeInsets.fromLTRB(0, 8, 0, bottomPad(context) + 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Section(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Stack(children: [
                      Avatar(name: u.name, url: u.avatarUrl, size: 64, filled: true),
                      if (_uploading)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(color: tk.scrim, shape: BoxShape.circle),
                            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: tk.accInk))),
                          ),
                        ),
                    ]),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(
                            child: Text(u.email ?? '',
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: tk.ink)),
                          ),
                          const SizedBox(width: 6),
                          EmailVerifiedBadge(verified: u.emailVerified),
                        ]),
                        const SizedBox(height: 2),
                        VerifiedLine(user: u),
                        const SizedBox(height: 6),
                        Tap(
                          onTap: _uploading ? null : _avatar,
                          child: Text('Schimbă fotografia', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.acc)),
                        ),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 16),
                  AppField(label: 'Nume', controller: _name, error: _errors['name'], autofillHints: const [AutofillHints.name]),
                  const SizedBox(height: 12),
                  AppField(
                    label: 'Telefon',
                    controller: _phone,
                    hint: '07xx xxx xxx',
                    keyboardType: TextInputType.phone,
                    error: _errors['phone'],
                    helper: 'Se afișează cumpărătorilor autentificați.',
                  ),
                  const SizedBox(height: 12),
                  Text('Oraș', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: tk.ink)),
                  const SizedBox(height: 6),
                  Tap(
                    onTap: () async {
                      final p = await showPlacePicker(context, _place);
                      if (p != null) setState(() => _place = p);
                    },
                    child: Container(
                      height: 44,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: tk.surf2,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _errors['city'] != null ? tk.danger : tk.line),
                      ),
                      child: Row(children: [
                        Expanded(
                          child: Text(_place?.city ?? 'Alege orașul', style: TextStyle(fontSize: 15, color: _place == null ? tk.mute : tk.ink)),
                        ),
                        SvgIcon(Ic.chevronDown, size: 16, strokeWidth: 2, color: tk.mute),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  AppField(label: 'Despre tine', controller: _bio, maxLines: 3, minHeight: 80, fontSize: 14, error: _errors['bio']),
                  const SizedBox(height: 16),
                  PillButton(label: 'Salvează modificările', loading: _saving, onTap: _save),
                ]),
              ),
              const SizedBox(height: 8),
              Section(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Schimbă parola', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink)),
                  const SizedBox(height: 12),
                  AppField(label: 'Parola actuală', controller: _current, obscure: true, error: _pwErrors['current_password'], autofillHints: const [AutofillHints.password]),
                  const SizedBox(height: 12),
                  AppField(
                    label: 'Parola nouă',
                    controller: _next,
                    obscure: true,
                    helper: 'Minim 8 caractere',
                    error: _pwErrors['new_password'],
                    autofillHints: const [AutofillHints.newPassword],
                  ),
                  const SizedBox(height: 12),
                  AppField(label: 'Confirmă parola nouă', controller: _confirm, obscure: true, error: _pwErrors['confirm']),
                  const SizedBox(height: 16),
                  PillButton(label: 'Schimbă parola', kind: PillKind.outline, loading: _savingPw, onTap: _changePassword),
                ]),
              ),
            ],
          ),
        ),
      ]),
    );
  }
}
