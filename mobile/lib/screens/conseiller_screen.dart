import 'package:flutter/material.dart';

import '../data/referentiels.dart';
import '../services/api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'meteo_screen.dart' show regionsTriees;
import 'shell.dart';

/// Conseiller : questions libres, réponses adaptées à la région, à la période et à la météo.
class ConseillerScreen extends StatefulWidget {
  final String? region;
  const ConseillerScreen({super.key, this.region});
  @override
  State<ConseillerScreen> createState() => _ConseillerScreenState();
}

class _Message {
  final bool user;
  String text;
  bool attente;
  _Message(this.user, this.text, {this.attente = false});
}

const _suggestions = [
  'Que puis-je cultiver en ce moment ?',
  'Puis-je semer cette semaine ?',
  'Quel engrais pour ce sol ?',
  'Comment préparer la prochaine saison ?',
];

class _ConseillerScreenState extends State<ConseillerScreen> {
  String? region;
  int periode = 3;
  int courante = 3;
  Map<String, String> regions = {};
  Map<String, dynamic>? fiche;
  final List<_Message> messages = [];
  final question = TextEditingController();
  final scroll = ScrollController();
  bool envoi = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    question.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      regions = await regionsTriees();
      courante = (await Api.instance.regions())['periode']['code'] as int;
      periode = courante;
    } catch (_) {}
    region = widget.region ?? await Api.instance.mainRegion();
    if (mounted) setState(() {});
    _synthese();
    try {
      final h = await Api.instance.history();
      if (!mounted) return;
      setState(() => messages.addAll(h.map((m) => _Message(m['role'] == 'user', m['content'] as String))));
      _bas();
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Future<void> _synthese() async {
    setState(() => fiche = null);
    try {
      final f = await Api.instance.region(region!, periode);
      if (mounted) setState(() => fiche = f);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  void _bas() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.animateTo(scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      });

  Future<void> _envoyer(String texte) async {
    texte = texte.trim();
    if (texte.isEmpty || envoi || region == null) return;
    final attente = _Message(false, '', attente: true);
    setState(() {
      envoi = true;
      messages
        ..add(_Message(true, texte))
        ..add(attente);
    });
    question.clear();
    _bas();
    try {
      final r = await Api.instance.sendMessage(texte, region!, periode);
      attente.text = r['content'] as String;
    } on ApiException catch (e) {
      attente.text = e.message;
    }
    if (!mounted) return;
    setState(() {
      attente.attente = false;
      envoi = false;
    });
    _bas();
  }

  Future<void> _effacer() async {
    try {
      await Api.instance.clearHistory();
      setState(messages.clear);
      if (mounted) showToast(context, 'Conversation effacée.');
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = PageLayout.padding(context);
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final selecteurs = [
      SizedBox(
        width: wide ? 260 : double.infinity,
        child: region == null || regions.isEmpty
            ? const SizedBox()
            : LabeledDropdown<String>(
                label: 'Région',
                value: region!,
                items: regions,
                onChanged: (v) {
                  setState(() => region = v);
                  _synthese();
                }),
      ),
      SizedBox(
        width: wide ? 260 : double.infinity,
        child: LabeledDropdown<int>(
          label: 'Période',
          value: periode,
          items: {for (var i = 0; i < 4; i++) i: '${kPeriodes[i]}${i == courante ? ' (en cours)' : ''}'},
          onChanged: (v) {
            setState(() => periode = v);
            _synthese();
          },
        ),
      ),
    ];

    return Column(children: [
      Expanded(
        child: ListView(
          controller: scroll,
          padding: pad.copyWith(bottom: 16),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  PageHead(
                    kicker: 'Conseiller agricole',
                    title: 'Posez votre question',
                    lead: 'Les réponses tiennent compte de la région choisie, de la saison et de la météo du jour.',
                    action: OutlinedButton(onPressed: messages.isEmpty ? null : _effacer, child: const Text('Effacer la conversation')),
                  ),
                  const SizedBox(height: 18),
                  Wrap(spacing: 12, runSpacing: 12, children: selecteurs),
                  const SizedBox(height: 18),
                  _Bulle(user: false, child: _syntheseContenu()),
                  for (final m in messages)
                    _Bulle(
                      user: m.user,
                      child: m.attente
                          ? const Row(mainAxisSize: MainAxisSize.min, children: [
                              SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                              SizedBox(width: 10),
                              Text('Le conseiller prépare sa réponse', style: TextStyle(fontSize: 13, color: AppColors.muted)),
                            ])
                          : m.user
                              ? Text(m.text, style: const TextStyle(color: Colors.white, fontSize: 14, height: 1.45))
                              : RichAnswer(m.text),
                    ),
                ]),
              ),
            ),
          ],
        ),
      ),
      Container(
        decoration: const BoxDecoration(color: AppColors.surface2, border: Border(top: BorderSide(color: AppColors.line))),
        padding: EdgeInsets.fromLTRB(pad.left, 10, pad.right, 12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (final q in _suggestions)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: Text(q, style: const TextStyle(fontSize: 12.5, color: AppColors.ink2)),
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.field),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                        onPressed: envoi ? null : () => _envoyer(q),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    controller: question,
                    minLines: 1,
                    maxLines: 5,
                    maxLength: 2000,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _envoyer,
                    decoration: const InputDecoration(hintText: 'Votre question sur vos cultures, votre sol, la météo', counterText: ''),
                  ),
                ),
                const SizedBox(width: 10),
                BusyButton(label: 'Envoyer', busy: envoi, onPressed: () => _envoyer(question.text)),
              ]),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _syntheseContenu() {
    final f = fiche;
    if (f == null) return const SizedBox(width: 420, child: Skeleton(height: 80));
    final nav = Navigation.of(context);
    final m = f['meteo'] as Map<String, dynamic>?;
    const base = TextStyle(fontSize: 14, height: 1.5, color: AppColors.ink);
    const gras = TextStyle(fontWeight: FontWeight.w700);
    final sol = m?['humidite_sol_pct'] as num?;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Dans la région '),
            TextSpan(text: f['nom'] as String, style: gras),
            TextSpan(
                text:
                    ', zone ${f['zone']['nom']}, la période ${(f['periode']['libelle'] as String).toLowerCase()} correspond à : ${(f['periode']['saison'] as String).toLowerCase()}.'),
          ]),
          style: base),
      if (m != null) ...[
        const SizedBox(height: 8),
        Text.rich(
            TextSpan(children: [
              TextSpan(text: "Aujourd'hui à ${f['chef_lieu']} : ", style: gras),
              TextSpan(
                  text:
                      "${(m['temperature_max'] as num).round()}° / ${(m['temperature_min'] as num).round()}°, ${fmt(m['pluie_du_jour_mm'] as num)} mm de pluie, sol à ${sol == null ? 'n.d.' : '${fmt(sol, 0)} %'} d'humidité. ${m['verdict']['explication']}"),
            ]),
            style: base),
      ],
      const SizedBox(height: 8),
      const Text('Ce que vous pouvez faire en cette période :', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      for (final c in (f['cultures_possibles'] as List)) _Puce(c as String),
      const SizedBox(height: 8),
      Text('Sol dominant : ${(f['sol']['nom'] as String).toLowerCase()}. ${f['sol']['description']}',
          style: const TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.45)),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        OutlinedButton(onPressed: () => nav.aller(Rubrique.calendrier, region: region), child: const Text('Voir le calendrier de la région')),
        OutlinedButton(onPressed: () => nav.aller(Rubrique.meteo, region: region), child: const Text('Voir la météo')),
      ]),
    ]);
  }
}

class _Bulle extends StatelessWidget {
  final bool user;
  final Widget child;
  const _Bulle({required this.user, required this.child});
  @override
  Widget build(BuildContext context) => Align(
        alignment: user ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width >= 700 ? 640 : double.infinity),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: user ? AppColors.green900 : AppColors.surface,
            border: user ? null : Border.all(color: AppColors.line),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(14),
              topRight: const Radius.circular(14),
              bottomLeft: Radius.circular(user ? 14 : 4),
              bottomRight: Radius.circular(user ? 4 : 14),
            ),
          ),
          child: child,
        ),
      );
}

class _Puce extends StatelessWidget {
  final String text;
  const _Puce(this.text);
  @override
  Widget build(BuildContext context) =>
      _PuceSpan(TextSpan(text: text), style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.ink));
}

class _PuceSpan extends StatelessWidget {
  final InlineSpan span;
  final TextStyle style;
  const _PuceSpan(this.span, {required this.style});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, top: 2, bottom: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(margin: const EdgeInsets.only(top: 9, right: 10), width: 5, height: 5, decoration: const BoxDecoration(color: AppColors.green700, shape: BoxShape.circle)),
          Expanded(child: Text.rich(span, style: style)),
        ]),
      );
}

/// Mise en forme simple des réponses : paragraphes, listes et passages en gras.
class RichAnswer extends StatelessWidget {
  final String text;
  const RichAnswer(this.text, {super.key});

  static final _item = RegExp(r'^\s*([-*]|\d+[.)])\s+');

  static InlineSpan _inline(String s) {
    final parts = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*');
    var last = 0;
    for (final m in re.allMatches(s)) {
      if (m.start > last) parts.add(TextSpan(text: s.substring(last, m.start)));
      parts.add(TextSpan(text: m.group(1), style: const TextStyle(fontWeight: FontWeight.w700)));
      last = m.end;
    }
    if (last < s.length) parts.add(TextSpan(text: s.substring(last)));
    return TextSpan(children: parts);
  }

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(fontSize: 14, height: 1.5, color: AppColors.ink);
    final blocs = text.trim().split(RegExp(r'\n{2,}'));
    final out = <Widget>[];
    for (final b in blocs) {
      if (out.isNotEmpty) out.add(const SizedBox(height: 8));
      for (final l in b.split('\n')) {
        if (l.trim().isEmpty) continue;
        if (_item.hasMatch(l)) {
          out.add(_PuceSpan(_inline(l.replaceFirst(_item, '')), style: style));
        } else {
          out.add(Text.rich(_inline(l.replaceAll(RegExp(r'^#+\s*'), '')), style: style));
        }
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: out);
  }
}
