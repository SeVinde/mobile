import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/licenses.dart';
import '../../../app/shell.dart';
import '../../../app/theme.dart';
import '../../../app/tokens.dart';
import '../../../core/auth/auth_controller.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/svg_icon.dart';
import '../../../core/ui/widgets.dart';
import '../../listing/presentation/listing_screen.dart';
import '../../notifications/data/notifications_repository.dart';
import '../../pages/data/pages_repository.dart';
import '../../pages/presentation/page_screen.dart';
import '../../search/data/saved_searches_repository.dart';
import '../data/account_repository.dart';
import 'email_verify_card.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await confirmDialog(context, title: 'Te deconectezi?', confirm: 'Deconectare', danger: true);
    if (!ok || !context.mounted) return;
    context.go('/');
    await ref.read(authControllerProvider.notifier).logout();
    if (context.mounted) showToast(context, 'Te-ai deconectat.');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final user = ref.watch(authControllerProvider).user;
    if (user == null) return const Scaffold(body: SizedBox());
    final stats = ref.watch(meStatsProvider);
    final s = stats.value;
    final searches = ref.watch(savedSearchesProvider).value;
    final tx = ref.watch(transactionsProvider).value;
    final unreadNotif = ref.watch(unreadNotificationsProvider).value ?? 0;
    final mode = ref.watch(themeControllerProvider);

    Widget menuRow(String label, List<String> icon, VoidCallback onTap, {String? value, int badge = 0}) => Tap(
          onTap: onTap,
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
            child: Row(children: [
              SvgIcon(icon, size: 18, strokeWidth: 1.7, color: tk.mute),
              const SizedBox(width: 12),
              Expanded(child: Text(label, style: TextStyle(fontSize: 14, color: tk.ink))),
              if (badge > 0) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(color: tk.acc, borderRadius: BorderRadius.circular(9)),
                  child: Text('$badge', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: tk.accInk)),
                ),
                const SizedBox(width: 12),
              ],
              if (value != null) ...[Text(value, style: TextStyle(fontSize: 13, color: tk.mute)), const SizedBox(width: 12)],
              SvgIcon(Ic.chevronRight, size: 14, strokeWidth: 2, color: tk.mute),
            ]),
          ),
        );

    Widget settingsRow(String label, {Widget? trailing, VoidCallback? onTap, Color? color, double height = 48}) => Tap(
          onTap: onTap,
          child: Container(
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
            child: Row(children: [
              Expanded(
                child: Text(label,
                    style: TextStyle(fontSize: 14, color: color ?? tk.ink, fontWeight: color != null ? FontWeight.w500 : FontWeight.w400)),
              ),
              ?trailing,
            ]),
          ),
        );

    Widget sectionLabel(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.5, color: tk.mute)),
        );

    final chevron = SvgIcon(Ic.chevronRight, size: 14, strokeWidth: 2, color: tk.mute);
    final version = ref.watch(appVersionProvider).value;

    // Link extern (atribuire / cod sursă): text în culoarea accentului + chevron.
    Widget linkValue(String text, {Key? key}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Text(text, key: key, style: TextStyle(fontSize: 13, color: tk.acc, fontWeight: FontWeight.w500)),
          const SizedBox(width: 8),
          chevron,
        ]);

    return Scaffold(
      backgroundColor: tk.bg,
      body: RefreshIndicator(
        color: tk.acc,
        edgeOffset: topInset(context),
        onRefresh: () async {
          ref.invalidate(savedSearchesProvider);
          ref.invalidate(transactionsProvider);
          ref.invalidate(unreadNotificationsProvider);
          await ref.read(authControllerProvider.notifier).refreshMe();
          await ref.refresh(meStatsProvider.future).catchError((_) => null);
        },
        child: ListView(
          padding: EdgeInsets.only(bottom: navBarClearance(context)),
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(16, topInset(context), 16, 16),
              decoration: BoxDecoration(color: tk.surf, border: Border(bottom: BorderSide(color: tk.line))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(height: 44, alignment: Alignment.centerLeft, child: const LargeTitle('Cont')),
                const SizedBox(height: 14),
                Row(children: [
                  Avatar(name: user.name, url: user.avatarUrl, size: 52, filled: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(user.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: tk.ink)),
                      const SizedBox(height: 2),
                      Text(
                        [if (user.email != null) user.email!, if (user.createdAt != null) 'membru din ${user.createdAt!.year}'].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: tk.mute),
                      ),
                    ]),
                  ),
                  Tap(
                    onTap: () => context.push('/seller/${user.id}'),
                    child: Text('Profil public', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: tk.acc)),
                  ),
                ]),
                const SizedBox(height: 14),
                stats.isLoading && s == null
                    ? const Skeleton(height: 52, radius: 12)
                    : StatGrid(valueSize: 16, cells: [
                        ('${s?.activeListings ?? user.stats.activeListings}', 'active'),
                        ('${s?.sold ?? user.stats.sold}', 'vândute'),
                        (((s?.reviewsCount ?? 0) == 0) ? '–' : fmtDecimal(s!.rating), 'rating'),
                        (fmtCompact(s?.totalViews ?? 0), 'vizualizări'),
                      ]),
              ]),
            ),
            EmailVerifyCard(user: user),
            const SizedBox(height: 8),
            Section(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                sectionLabel('ANUNȚURI'),
                menuRow('Anunțurile mele', Ic.listings, () => context.push('/my-listings'),
                    value: s == null ? null : '${s.activeListings} ${s.activeListings == 1 ? 'activ' : 'active'}'),
                menuRow('Oferte primite', Ic.offers, () => context.go('/chats?tab=sell'), badge: s?.offersReceivedPending ?? 0),
                menuRow('Căutări salvate', Ic.bell, () => context.go('/favs?tab=searches'), value: searches == null ? null : '${searches.length}'),
                menuRow('Istoric tranzacții', Ic.clock, () => context.push('/transactions'), value: tx == null ? null : '${tx.length}'),
              ]),
            ),
            const SizedBox(height: 8),
            Section(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                sectionLabel('SETĂRI'),
                settingsRow(
                  'Temă',
                  height: 52,
                  trailing: Segmented<ThemeMode>(
                    options: const {ThemeMode.light: 'Luminoasă', ThemeMode.dark: 'Întunecată'},
                    selected: mode == ThemeMode.dark ? ThemeMode.dark : ThemeMode.light,
                    onSelect: (m) => ref.read(themeControllerProvider.notifier).set(m),
                    expand: false,
                    height: 30,
                    fontSize: 13,
                  ),
                ),
                settingsRow('Notificări',
                    onTap: () => context.push('/notifications'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(unreadNotif > 0 ? '$unreadNotif noi' : 'Push, e-mail',
                          style: TextStyle(fontSize: 13, color: unreadNotif > 0 ? tk.acc : tk.mute, fontWeight: unreadNotif > 0 ? FontWeight.w600 : null)),
                    ])),
                settingsRow('Date personale și securitate', onTap: () => context.push('/profile'), trailing: chevron),
                settingsRow('Utilizatori blocați', onTap: () => context.push('/blocked'), trailing: chevron),
                settingsRow('Ajutor', onTap: () => context.push('/help'), trailing: chevron),
                settingsRow('Deconectare', color: tk.danger, onTap: () => _logout(context, ref)),
              ]),
            ),
            const SizedBox(height: 8),
            Section(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                sectionLabel('DESPRE'),
                settingsRow('Termeni și condiții', onTap: () => context.push('/pages/${PageSlugs.terms}'), trailing: chevron),
                settingsRow('Politica de confidențialitate', onTap: () => context.push('/pages/${PageSlugs.privacy}'), trailing: chevron),
                settingsRow('Despre SeVinde', onTap: () => context.push('/pages/${PageSlugs.about}'), trailing: chevron),
                settingsRow(attributionText,
                    onTap: () => openContentLink(context, attributionUrl),
                    trailing: linkValue('github.com/SeVinde', key: const Key('attribution-link'))),
                settingsRow('Cod sursă ($projectLicense)',
                    onTap: () => openContentLink(context, sourceCodeUrl),
                    trailing: linkValue('SeVinde/mobile', key: const Key('source-link'))),
                settingsRow('Licențe',
                    onTap: () => showLicensePage(
                          context: context,
                          applicationName: 'SeVinde',
                          applicationVersion: version,
                          applicationLegalese: '$attributionText — $attributionUrl\n'
                              'Licență $projectLicense · cod sursă: $sourceCodeUrl',
                        ),
                    trailing: chevron),
                settingsRow('Versiune',
                    trailing: Text(version ?? '–',
                        key: const Key('app-version'),
                        style: TextStyle(fontFamily: tk.monoFontFamily, fontSize: 12, color: tk.mute))),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
