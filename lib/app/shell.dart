import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/ui/svg_icon.dart';
import '../core/ui/widgets.dart';
import '../features/account/data/account_repository.dart';
import 'tokens.dart';

/// Înălțimea barei de jos (design: 84 px).
double navBarHeight(BuildContext context) {
  final b = MediaQuery.paddingOf(context).bottom;
  return 56 + math.max(28.0, b);
}

/// Spațiul de jos pe care trebuie să-l lase ecranele din taburi.
double navBarClearance(BuildContext context) => navBarHeight(context) + 8;

/// Scheletul taburilor: conținutul + bara de navigare translucidă.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    // Back (Android) de pe un tab secundar revine pe Acasă; doar de pe Acasă
    // iese din aplicație. Paginile împinse în ramuri se închid înainte (go_router
    // încearcă întâi navigatorul ramurii).
    return PopScope(
      canPop: shell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && shell.currentIndex != 0) shell.goBranch(0);
      },
      child: Scaffold(
        extendBody: true,
        body: shell,
        bottomNavigationBar: SvNavBar(
          index: shell.currentIndex,
          onTab: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
          onPublish: () {
            FocusManager.instance.primaryFocus?.unfocus();
            context.push('/publish');
          },
        ),
      ),
    );
  }
}

/// Bara de jos custom: Acasă, Salvate, Publică (+), Mesaje (badge), Cont.
class SvNavBar extends ConsumerWidget {
  const SvNavBar({super.key, required this.index, required this.onTab, required this.onPublish});

  /// Indexul ramurii: 0 Acasă, 1 Salvate, 2 Mesaje, 3 Cont.
  final int index;
  final ValueChanged<int> onTab;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final unread = ref.watch(meStatsProvider).value?.unreadMessages ?? 0;
    Color c(int i) => index == i ? tk.acc : tk.mute;

    Widget item(int i, List<String> icon, String label, {int badge = 0}) => Expanded(
          child: Tap(
            onTap: () => onTab(i),
            semanticLabel: label,
            child: SizedBox(
              height: 50,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SvgIcon(icon, size: 22, color: c(i)),
                      const SizedBox(height: 3),
                      Text(label, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: c(i))),
                    ],
                  ),
                  if (badge > 0)
                    Positioned(
                      top: 2,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Transform.translate(
                          offset: const Offset(14, 0),
                          child: Container(
                            constraints: const BoxConstraints(minWidth: 16),
                            height: 16,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            decoration: BoxDecoration(color: tk.danger, borderRadius: BorderRadius.circular(14)),
                            // widthFactor: 1 – altfel `alignment` întinde pastila pe toată lățimea.
                            child: Center(
                              widthFactor: 1,
                              child: Text(badge > 99 ? '99+' : '$badge',
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: tk.onDanger)),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );

    return BlurBar(
      color: tk.navBg,
      child: Container(
        height: navBarHeight(context),
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
        alignment: Alignment.topCenter,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            item(0, Ic.home, 'Acasă'),
            item(1, Ic.heart, 'Salvate'),
            Expanded(
              child: Tap(
                onTap: onPublish,
                semanticLabel: 'Publică un anunț',
                child: SizedBox(
                  height: 50,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 26,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: tk.acc, borderRadius: BorderRadius.circular(13)),
                        child: SvgIcon(Ic.plus, size: 16, strokeWidth: 2.6, color: tk.accInk),
                      ),
                      const SizedBox(height: 3),
                      Text('Publică', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: tk.acc)),
                    ],
                  ),
                ),
              ),
            ),
            item(2, Ic.chat, 'Mesaje', badge: unread),
            item(3, Ic.user, 'Cont'),
          ],
        ),
      ),
    );
  }
}
