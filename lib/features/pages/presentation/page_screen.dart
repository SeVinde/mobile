import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app/tokens.dart';
import '../../../core/format/format.dart';
import '../../../core/ui/widgets.dart';
import '../data/pages_repository.dart';

final _slugRe = RegExp(r'^[a-z0-9][a-z0-9_-]*$');

/// Deschide un link din conținutul unei pagini:
/// - `privacy`, `terms`… (slug simplu, ca în paginile din backend) → `/pages/<slug>`;
/// - `/pages/privacy`, `/help`… → navigare în aplicație;
/// - `https:`, `mailto:`, `tel:` → aplicația externă potrivită.
Future<void> openContentLink(BuildContext context, String? href) async {
  if (href == null || href.trim().isEmpty) return;
  final link = href.trim();
  if (_slugRe.hasMatch(link)) {
    context.push('/pages/$link');
    return;
  }
  if (link.startsWith('/')) {
    context.push(link);
    return;
  }
  final uri = Uri.tryParse(link);
  var ok = false;
  if (uri != null && uri.hasScheme) {
    try {
      ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
  }
  if (!ok && context.mounted) showToast(context, 'Nu am putut deschide linkul.', error: true);
}

/// Stilurile markdown derivate din [AppTokens].
MarkdownStyleSheet pageMarkdownStyle(BuildContext context) {
  final tk = context.tk;
  final base = TextStyle(fontSize: 15, height: 1.55, color: tk.ink, fontFamily: tk.fontFamily);
  return MarkdownStyleSheet(
    p: base,
    a: TextStyle(color: tk.acc, fontWeight: FontWeight.w600, decoration: TextDecoration.underline, decorationColor: tk.acc.withValues(alpha: 0.35)),
    strong: const TextStyle(fontWeight: FontWeight.w700),
    em: const TextStyle(fontStyle: FontStyle.italic),
    h1: base.copyWith(fontSize: 22, height: 1.25, fontWeight: FontWeight.w700, letterSpacing: -0.5),
    h1Padding: const EdgeInsets.only(top: 4),
    h2: base.copyWith(fontSize: 17, height: 1.3, fontWeight: FontWeight.w700, letterSpacing: -0.2),
    h2Padding: const EdgeInsets.only(top: 10),
    h3: base.copyWith(fontSize: 15, height: 1.35, fontWeight: FontWeight.w600),
    h3Padding: const EdgeInsets.only(top: 6),
    h4: base.copyWith(fontSize: 14, fontWeight: FontWeight.w600, color: tk.mute),
    h5: base.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: tk.mute),
    h6: base.copyWith(fontSize: 12, fontWeight: FontWeight.w600, color: tk.mute, letterSpacing: 0.4),
    blockSpacing: 12,
    listIndent: 22,
    listBullet: base.copyWith(color: tk.acc, fontWeight: FontWeight.w700),
    listBulletPadding: const EdgeInsets.only(right: 6),
    tableHead: base.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
    tableBody: base.copyWith(fontSize: 14),
    tableBorder: TableBorder.all(color: tk.line),
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    blockquote: base.copyWith(color: tk.ink),
    blockquotePadding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
    blockquoteDecoration: BoxDecoration(
      color: tk.soft,
      borderRadius: BorderRadius.circular(10),
      border: Border(left: BorderSide(color: tk.acc, width: 3)),
    ),
    code: TextStyle(fontFamily: tk.monoFontFamily, fontSize: 13, color: tk.ink, backgroundColor: tk.surf2),
    codeblockPadding: const EdgeInsets.all(12),
    codeblockDecoration: BoxDecoration(color: tk.surf2, borderRadius: BorderRadius.circular(10)),
    horizontalRuleDecoration: BoxDecoration(border: Border(top: BorderSide(color: tk.line))),
  );
}

/// Elimină un `# Titlu` de la început identic cu titlul din antet.
String stripLeadingTitle(String body, String title) {
  final trimmed = body.trimLeft();
  final nl = trimmed.indexOf('\n');
  final first = (nl < 0 ? trimmed : trimmed.substring(0, nl)).trim();
  if (first.startsWith('# ') && first.substring(2).trim().toLowerCase() == title.trim().toLowerCase()) {
    return nl < 0 ? '' : trimmed.substring(nl + 1).trimLeft();
  }
  return body;
}

/// Ecran generic pentru paginile de conținut din API
/// (`terms`, `privacy`, `help`, `about`).
class PageScreen extends ConsumerWidget {
  const PageScreen({super.key, required this.slug});
  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tk = context.tk;
    final async = ref.watch(pageProvider(slug));
    final page = async.value;
    final title = (page?.title.isNotEmpty ?? false) ? page!.title : PageSlugs.titleFor(slug);

    Widget body;
    if (page != null) {
      body = RefreshIndicator(
        color: tk.acc,
        onRefresh: () async {
          await ref.read(pagesRepositoryProvider).page(slug, force: true).catchError((Object e) {
            if (context.mounted) showError(context, e);
            return page;
          });
          ref.invalidate(pageProvider(slug));
        },
        child: ListView(
          key: const Key('page-content'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(0, 8, 0, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            Section(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
              child: MarkdownBody(
                data: stripLeadingTitle(page.body, title),
                styleSheet: pageMarkdownStyle(context),
                onTapLink: (text, href, _) => openContentLink(context, href),
              ),
            ),
            // Unele pagini își au deja data în text („Ultima actualizare: …”).
            if (page.updatedAt != null && !page.body.contains('Ultima actualizare'))
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
                child: Text(
                  'Ultima actualizare: ${page.updatedAt!.day} ${monthYear(page.updatedAt!)}',
                  style: TextStyle(fontSize: 12, color: tk.mute),
                ),
              ),
          ],
        ),
      );
    } else if (async.hasError) {
      body = ListView(
        children: [ErrorView(error: async.error!, onRetry: () => ref.invalidate(pageProvider(slug)))],
      );
    } else {
      body = ListView(
        key: const Key('page-loading'),
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: const [
          Section(
            padding: EdgeInsets.fromLTRB(18, 20, 18, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Skeleton(width: 180, height: 18),
              SizedBox(height: 16),
              Skeleton(height: 12),
              SizedBox(height: 8),
              Skeleton(height: 12),
              SizedBox(height: 8),
              Skeleton(width: 220, height: 12),
              SizedBox(height: 22),
              Skeleton(width: 140, height: 15),
              SizedBox(height: 14),
              Skeleton(height: 12),
              SizedBox(height: 8),
              Skeleton(width: 260, height: 12),
            ]),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(children: [
        BackHeader(title: title),
        ExpandedBelowHeader(child: body),
      ]),
    );
  }
}
