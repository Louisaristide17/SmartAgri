import 'package:flutter/material.dart';

import '../data/referentiels.dart';
import '../services/api.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Liste des régions triées par nom, pour les sélecteurs.
Future<Map<String, String>> regionsTriees() async {
  final r = await Api.instance.regions();
  final l = (r['regions'] as List).cast<Map<String, dynamic>>()..sort((a, b) => (a['nom'] as String).compareTo(b['nom'] as String));
  return {for (final x in l) x['id'] as String: x['nom'] as String};
}

/// Météo agricole : météo réelle du chef-lieu de la région et verdict de semis.
class MeteoScreen extends StatefulWidget {
  final String? region;
  const MeteoScreen({super.key, this.region});
  @override
  State<MeteoScreen> createState() => _MeteoScreenState();
}

class _MeteoScreenState extends State<MeteoScreen> {
  String? region;
  Map<String, String> regions = {};
  Map<String, dynamic>? fiche;
  String? erreur;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      regions = await regionsTriees();
    } catch (_) {}
    await _afficher(widget.region ?? await Api.instance.mainRegion());
  }

  Future<void> _afficher(String id) async {
    setState(() {
      region = id;
      fiche = null;
      erreur = null;
    });
    try {
      final f = await Api.instance.region(id);
      if (mounted && region == id) setState(() => fiche = f);
    } catch (e) {
      if (mounted) setState(() => erreur = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = fiche;
    final selecteur = SizedBox(
      width: 260,
      child: region == null || regions.isEmpty
          ? const SizedBox()
          : LabeledDropdown<String>(label: 'Région', value: region!, items: regions, onChanged: _afficher),
    );
    return PageLayout(children: [
      PageHead(
        kicker: 'Météo agricole',
        title: f == null ? 'Chargement' : '${f['chef_lieu']}, ${f['nom']}',
        lead: f == null ? null : 'Prévisions sur 7 jours et repères de saison pour la zone ${f['zone']['nom']}.',
        action: selecteur,
      ),
      if (erreur != null)
        EmptyNote(erreur!)
      else if (f == null) ...[
        const Skeleton(height: 70),
        const Skeleton(height: 220),
      ] else
        ..._corps(f),
    ]);
  }

  List<Widget> _corps(Map<String, dynamic> f) {
    final nav = Navigation.of(context);
    final m = f['meteo'] as Map<String, dynamic>?;
    final normales = _normales(f);
    final saison = _saison(f, nav);
    Widget duo(Widget a, Widget b, {int fa = 3, int fb = 2}) => LayoutBuilder(builder: (context, c) {
          if (c.maxWidth < 760) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 16), b]);
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: fa, child: a), const SizedBox(width: 16), Expanded(flex: fb, child: b)]),
          );
        });
    if (m == null) {
      return [
        const AlertBox(
          tone: AlertTone.ochre,
          icon: Icons.error_outline,
          title: 'Météo indisponible',
          text: 'Le service météo ne répond pas pour le moment. Réessayez dans quelques minutes.',
        ),
        duo(normales, saison),
      ];
    }
    return [
      AlertBox.verdict(m['verdict'] as Map<String, dynamic>, prefix: "Aujourd'hui : "),
      duo(_aujourdhui(m), _jours(m), fa: 2, fb: 3),
      duo(normales, saison),
    ];
  }

  Widget _aujourdhui(Map<String, dynamic> m) {
    final prev = (m['previsions'] as List?) ?? const [];
    final code = prev.isEmpty ? null : prev.first['code_meteo'] as int?;
    final sol = m['humidite_sol_pct'] as num?;
    Widget kv(String k, String v) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Kicker(k, color: AppColors.sidebarMuted),
            const SizedBox(height: 4),
            Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15)),
          ]),
        );
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: AppColors.green900, borderRadius: BorderRadius.circular(14)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Kicker("Aujourd'hui${code != null ? ', ${weatherLabel(code).toLowerCase()}' : ''}", color: AppColors.sidebarMuted),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Icon(weatherIcon(code), color: AppColors.ochre300, size: 40),
          const SizedBox(width: 16),
          Text('${(m['temperature_max'] as num).round()}°', style: titleStyle(48, color: Colors.white)),
          const SizedBox(width: 12),
          Text('min. ${(m['temperature_min'] as num).round()}°', style: const TextStyle(color: AppColors.sidebarText, fontSize: 14)),
        ]),
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          kv("Humidité de l'air", m['humidite_air_pct'] == null ? 'n.d.' : '${m['humidite_air_pct']} %'),
          kv('Humidité du sol', sol == null ? 'n.d.' : '${fmt(sol, 0)} %'),
          kv('Pluie du jour', '${fmt(m['pluie_du_jour_mm'] as num)} mm'),
        ]),
      ]),
    );
  }

  Widget _jours(Map<String, dynamic> m) {
    final prev = ((m['previsions'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PanelHead('Prochains jours', trailing: Kicker('Pluie des 7 derniers jours : ${fmt(m['pluie_7j_passes_mm'] as num, 0)} mm')),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final d in prev)
              Container(
                width: 78,
                margin: const EdgeInsets.only(right: 8),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.line2)),
                child: Column(children: [
                  Kicker(dayLabel(d['date'] as String)),
                  const SizedBox(height: 8),
                  Icon(weatherIcon(d['code_meteo'] as int?), color: AppColors.green700, size: 22),
                  const SizedBox(height: 8),
                  Text('${(d['temperature_max'] as num).round()}°', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text('${(d['temperature_min'] as num).round()}°', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  const SizedBox(height: 6),
                  Text('${fmt(d['pluie_mm'] as num)} mm',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: (d['pluie_mm'] as num) > 0.5 ? AppColors.blue700 : AppColors.muted)),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        const Text('Source : Open-Meteo, données mises à jour toutes les 30 minutes.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
      ]),
    );
  }

  Widget _normales(Map<String, dynamic> f) {
    final v = (f['pluie_normale_mm'] as List).cast<num>();
    final total = v.fold<num>(0, (a, b) => a + b);
    final mois = DateTime.now().month - 1;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PanelHead('Pluies moyennes par mois', trailing: Kicker('Environ ${fmt(total, 0)} mm par an')),
        SizedBox(
          height: 150,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 12; i++)
              Expanded(
                child: Tooltip(
                  message: '${capitalize(kMoisLong[i])} : ${v[i]} mm',
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      height: (v[i] / 500 * 120).clamp(3, 120).toDouble(),
                      decoration: BoxDecoration(
                        color: i == mois ? AppColors.ochre500 : AppColors.green300,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(kMois[i][0], style: TextStyle(fontSize: 11, color: i == mois ? AppColors.ink : AppColors.muted, fontWeight: i == mois ? FontWeight.w700 : FontWeight.w500)),
                  ]),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        const Text('Normales indicatives pour la zone.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
      ]),
    );
  }

  Widget _saison(Map<String, dynamic> f, Navigation nav) => Panel(
        color: AppColors.ochre100,
        border: AppColors.ochre100,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('En ce moment : ${(f['periode']['saison'] as String).toLowerCase()}', style: titleStyle(16, color: AppColors.ochre900)),
          const SizedBox(height: 8),
          const Text('Cultures et travaux de la période :', style: TextStyle(fontSize: 13, color: AppColors.ochre900)),
          const SizedBox(height: 10),
          Wrap(spacing: 6, runSpacing: 6, children: [for (final c in (f['cultures_possibles'] as List)) TagChip(c as String, bg: Colors.white)]),
          const SizedBox(height: 10),
          TextButton(
            onPressed: () => nav.aller(Rubrique.conseiller, region: region),
            style: TextButton.styleFrom(padding: EdgeInsets.zero, foregroundColor: AppColors.ochre900),
            child: const Text('Demander conseil pour cette région', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ),
        ]),
      );
}
