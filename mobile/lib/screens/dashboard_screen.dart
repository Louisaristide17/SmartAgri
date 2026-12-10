import 'package:flutter/material.dart';

import '../data/referentiels.dart';
import '../services/api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Tableau de bord : synthèse des parcelles, travaux du moment et avis de semis.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

/// Fiches des régions où se trouvent les parcelles.
Future<Map<String, Map<String, dynamic>>> fichesRegions(List<dynamic> parcelles) async {
  final ids = {for (final p in parcelles) p['region'] as String?}.whereType<String>().toList();
  final fiches = await Future.wait(ids.map((id) => Api.instance.region(id).then<Map<String, dynamic>?>((f) => f).catchError((_) => null)));
  return {
    for (var i = 0; i < ids.length; i++)
      if (fiches[i] != null) ids[i]: fiches[i]!,
  };
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool loading = true;
  List<dynamic> parcelles = [];
  Map<String, Map<String, dynamic>> fiches = {};
  Map<String, dynamic>? main;
  Map<String, String> noms = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      parcelles = await Api.instance.parcelles();
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
    final mainId = await Api.instance.mainRegion();
    fiches = await fichesRegions(parcelles);
    main = fiches[mainId];
    if (main == null) {
      try {
        main = await Api.instance.region(mainId);
      } catch (_) {}
    }
    try {
      final r = await Api.instance.regions();
      noms = {for (final x in (r['regions'] as List)) x['id'] as String: x['nom'] as String};
    } catch (_) {}
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final nav = Navigation.of(context);
    final prenom = (Api.instance.user?['firstname'] as String?) ?? '';
    return RefreshIndicator(
      onRefresh: () async {
        Api.instance.invalidate('parcelles');
        await _load();
      },
      child: PageLayout(children: [
        PageHead(
          kicker: todayLabel(),
          title: 'Bonjour $prenom',
          lead: 'Voici ce qui demande votre attention sur vos parcelles.',
          action: FilledButton.icon(
            onPressed: () => nav.aller(Rubrique.parcelles, nouvelle: true),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Nouvelle parcelle'),
          ),
        ),
        _stats(),
        LayoutBuilder(builder: (context, c) {
          final travaux = _travaux(nav);
          final semer = _semer(nav);
          if (c.maxWidth < 760) return Column(children: [travaux, const SizedBox(height: 20), semer]);
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 3, child: travaux),
            const SizedBox(width: 20),
            Expanded(flex: 2, child: semer),
          ]);
        }),
        _liste(nav),
      ]),
    );
  }

  Widget _stats() {
    Widget stat(String k, String v, String sub, {double size = 26}) => Panel(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Kicker(k),
            const SizedBox(height: 8),
            loading ? const Skeleton(height: 30) : Text(v, style: titleStyle(size), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 6),
            Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.muted), maxLines: 1, overflow: TextOverflow.ellipsis),
          ]),
        );
    final surface = parcelles.fold<double>(0, (s, p) => s + (p['superficie'] as num).toDouble());
    final actives = parcelles.where((p) => p['statut'] == 'active').length;
    final repos = parcelles.length - actives;
    final m = main?['meteo'] as Map<String, dynamic>?;
    final items = [
      stat('Surface suivie', '${fmt(surface)} ha', '${parcelles.length} parcelle${parcelles.length > 1 ? 's' : ''}'),
      stat('Parcelles en culture', '$actives', '$repos en repos ou récoltée${repos > 1 ? 's' : ''}'),
      stat('Pluie attendue sur 7 jours', m == null ? 'n.d.' : '${fmt(m['pluie_7j_prevus_mm'] as num, 0)} mm', (main?['chef_lieu'] as String?) ?? ''),
      stat('Saison en cours', (main?['periode']?['saison'] as String?) ?? 'n.d.', (main?['zone']?['nom'] as String?) ?? '', size: 18),
    ];
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 900 ? 4 : 2;
      final w = (c.maxWidth - (cols - 1) * 14) / cols;
      return Wrap(spacing: 14, runSpacing: 14, children: [for (final i in items) SizedBox(width: w, height: 128, child: i)]);
    });
  }

  Widget _lien(String label, VoidCallback onTap) => TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36), foregroundColor: AppColors.green700),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      );

  Widget _travaux(Navigation nav) {
    final travaux = travauxAPrevoir(parcelles, fiches);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PanelHead('Travaux du moment', trailing: _lien('Voir le calendrier', () => nav.aller(Rubrique.calendrier))),
        if (loading)
          const Skeleton(height: 120)
        else if (travaux.isEmpty)
          const EmptyNote('Aucun semis ni récolte prévu ce mois-ci ou le mois prochain pour vos cultures.')
        else
          for (final (i, t) in travaux.take(6).indexed) ...[
            if (i > 0) const Divider(height: 20),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 118,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: t.type == 'semis'
                      ? Pill(t.enCours ? 'En cours' : 'Mois prochain')
                      : Pill(t.enCours ? 'En cours' : 'Mois prochain', bg: AppColors.ochre100, fg: AppColors.ochre900),
                ),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.titre, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text('${t.parcelle['nom']}, ${fmt(t.parcelle['superficie'] as num)} ha, ${t.quand}',
                      style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                ]),
              ),
            ]),
          ],
      ]),
    );
  }

  Widget _semer(Navigation nav) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text("Semer aujourd'hui ?", style: titleStyle(16)),
          const SizedBox(height: 12),
          if (loading)
            const Skeleton(height: 120)
          else if (fiches.isEmpty)
            const EmptyNote('Ajoutez une parcelle et sa région pour recevoir ces indications.')
          else
            for (final f in fiches.values) ...[
              f['meteo'] == null
                  ? AlertBox(tone: AlertTone.ochre, icon: Icons.error_outline, title: f['nom'] as String, text: 'Météo indisponible pour le moment.')
                  : AlertBox.verdict(f['meteo']['verdict'] as Map<String, dynamic>, prefix: '${f['nom']} : '),
              const SizedBox(height: 10),
            ],
          Align(alignment: Alignment.centerLeft, child: _lien('Voir la météo détaillée', () => nav.aller(Rubrique.meteo))),
        ]),
      );

  Widget _liste(Navigation nav) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PanelHead('Mes parcelles', trailing: _lien('Gérer les parcelles', () => nav.aller(Rubrique.parcelles))),
          if (loading)
            const Skeleton(height: 120)
          else if (parcelles.isEmpty)
            const EmptyNote("Vous n'avez pas encore de parcelle.")
          else
            for (final (i, p) in parcelles.indexed) ...[
              if (i > 0) const Divider(height: 22),
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p['nom'] as String, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      '${libelle(kCultures, p['culture'])}, ${fmt(p['superficie'] as num)} ha, ${noms[p['region']] ?? 'région non renseignée'}, sol ${libelle(kTypesSol, p['type_sol']).toLowerCase()}',
                      style: const TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                  ]),
                ),
                const SizedBox(width: 10),
                p['statut'] == 'active'
                    ? Pill(libelle(kStatuts, p['statut']))
                    : Pill(libelle(kStatuts, p['statut']), bg: AppColors.ochre100, fg: AppColors.ochre900),
              ]),
            ],
        ]),
      );
}
