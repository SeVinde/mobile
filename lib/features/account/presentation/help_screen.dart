import 'package:flutter/material.dart';

import '../../../app/config.dart';
import '../../../app/tokens.dart';
import '../../../core/ui/widgets.dart';

const _faq = [
  (
    'Cât costă să public un anunț?',
    'Publicarea este gratuită. Pentru a opri spamul îți cerem o verificare rapidă de securitate (reCAPTCHA) la fiecare anunț.',
  ),
  ('Cât timp rămâne activ un anunț?', 'Anunțurile sunt active 60 de zile de la publicare. Le poți reactiva oricând din „Anunțurile mele”.'),
  (
    'Cum funcționează ofertele?',
    'Pe anunțurile care acceptă oferte poți propune un preț. Vânzătorul poate accepta, refuza sau trimite o contraofertă. Oferta expiră în 48 de ore.',
  ),
  ('De ce nu se vede locația exactă?', 'Pentru siguranță afișăm doar o zonă aproximativă (aprox. 500 m) în jurul locației anunțului.'),
  (
    'Cum mă protejez de înșelătorii?',
    'Nu trimite bani în avans, verifică produsul la predare și folosește chatul din aplicație. Raportează orice anunț suspect.',
  ),
  ('Cum șterg contul?', 'Scrie-ne la suport@sevinde.ro de pe adresa contului și îl ștergem împreună cu datele asociate.'),
];

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tk = context.tk;
    return Scaffold(
      backgroundColor: tk.bg,
      body: Column(
        children: [
          const BackHeader(title: 'Ajutor'),
          ExpandedBelowHeader(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                Section(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < _faq.length; i++)
                        Theme(
                          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                          child: Container(
                            decoration: BoxDecoration(
                              border: i > 0 ? Border(top: BorderSide(color: tk.line)) : null,
                            ),
                            // Material propriu: altfel fundalul Section ascunde efectele ListTile (assert în debug).
                            child: Material(
                              type: MaterialType.transparency,
                              child: ExpansionTile(
                                title: Text(
                                  _faq[i].$1,
                                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: tk.ink),
                                ),
                                iconColor: tk.acc,
                                collapsedIconColor: tk.mute,
                                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                                expandedAlignment: Alignment.centerLeft,
                                children: [Text(_faq[i].$2, style: TextStyle(fontSize: 14, height: 1.5, color: tk.mute))],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Section(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Contact',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: tk.ink),
                      ),
                      const SizedBox(height: 6),
                      Text('suport@sevinde.ro · răspundem în 1–2 zile lucrătoare.', style: TextStyle(fontSize: 14, color: tk.mute, height: 1.4)),
                      const SizedBox(height: 10),
                      Text(
                        'Server: $apiBaseUrl',
                        style: TextStyle(fontFamily: tk.monoFontFamily, fontSize: 11, color: tk.mute),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
