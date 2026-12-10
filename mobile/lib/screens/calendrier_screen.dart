import 'package:flutter/material.dart';

import '../data/referentiels.dart';
import '../services/api.dart';
import '../theme.dart';
import '../widgets/calendrier_grid.dart';
import '../widgets/carte_agricole.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Calendrier cultural : semis et récoltes de la région choisie sur la carte.
class CalendrierScreen extends StatefulWidget {
  final String? region;
  const CalendrierScreen({super.key, this.region});
  @override
  State<CalendrierScreen> createState() => _CalendrierScreenState();
}

class _CalendrierScreenState extends State<CalendrierScreen> {
  String? region;
  List<dynamic> parcelles = [];
  Map<String, dynamic>? fiche;
  String? erreur;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      parcelles = await Api.instance.parcelles();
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
    final nav = Navigation.of(context);
    final f = fiche;
    final head = f == null
        ? const Skeleton(height: 70)
        : PageHead(
            kicker: 'Calendrier cultural',
            title: f['nom'] as String,
            lead: 'Zone ${f['zone']['nom']}. ${f['zone']['description']}',
            action: FilledButton(onPressed: () => nav.aller(Rubrique.conseiller, region: region), child: const Text('Demander conseil')),
          );
    return PageLayout(
      sideFirstOnPhone: true,
      side: region == null ? null : CarteAgricole(region: region!, parcelles: parcelles, onRegion: (id) {
        if (id != region) _afficher(id);
      }),
      children: [
        if (erreur != null) EmptyNote(erreur!) else head,
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 10, children: [
              Text('Périodes de semis et de récolte', style: titleStyle(16)),
              const LegendeCalendrier(),
            ]),
            const SizedBox(height: 14),
            f == null ? const Skeleton(height: 300) : CalendrierGrid(fiche: f),
            const SizedBox(height: 12),
            const Text(
              "Les dates exactes dépendent de l'installation des pluies dans votre localité. Consultez la météo du jour avant de semer.",
              style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.4),
            ),
          ]),
        ),
        if (f != null) _mesParcelles(f),
      ],
    );
  }

  Widget _mesParcelles(Map<String, dynamic> f) {
    final ici = parcelles.where((p) => p['region'] == region).toList();
    final travaux = travauxAPrevoir(ici, {region!: f});
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PanelHead('Mes parcelles dans cette région', trailing: Kicker('${ici.length} parcelle${ici.length > 1 ? 's' : ''}')),
        if (ici.isEmpty)
          const EmptyNote("Aucune de vos parcelles n'est dans cette région.")
        else
          for (final (i, p) in ici.indexed) ...[
            if (i > 0) const Divider(height: 22),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p['nom'] as String, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                  const SizedBox(height: 2),
                  Text('${libelle(kCultures, p['culture'])}, ${fmt(p['superficie'] as num)} ha', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                ]),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  () {
                    final t = travaux.where((x) => x.parcelle['id'] == p['id']).toList();
                    return t.isEmpty ? 'Pas de semis ni de récolte ce mois-ci' : t.map((x) => '${x.titre}, ${x.quand}').join('\n');
                  }(),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 13, height: 1.45),
                ),
              ),
            ]),
          ],
      ]),
    );
  }
}
