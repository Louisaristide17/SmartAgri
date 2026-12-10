import 'package:flutter/material.dart';

import '../data/referentiels.dart';
import '../services/api.dart';
import '../theme.dart';
import '../widgets/carte_agricole.dart';
import '../widgets/common.dart';
import 'shell.dart';

/// Parcelles : liste, création, modification, suppression, estimation de rendement et carte.
class ParcellesScreen extends StatefulWidget {
  final bool nouvelle;
  const ParcellesScreen({super.key, this.nouvelle = false});
  @override
  State<ParcellesScreen> createState() => _ParcellesScreenState();
}

class _ParcellesScreenState extends State<ParcellesScreen> {
  List<dynamic> parcelles = [];
  List<Map<String, dynamic>> regions = [];
  bool loading = true;
  String filtre = '';
  String? region;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final r = await Api.instance.regions();
      regions = (r['regions'] as List).cast<Map<String, dynamic>>();
    } catch (_) {}
    await _charger();
    region ??= parcelles.isNotEmpty && parcelles.first['region'] != null ? parcelles.first['region'] as String : await Api.instance.mainRegion();
    if (mounted) setState(() {});
    if (widget.nouvelle && mounted) _formulaire();
  }

  Future<void> _charger() async {
    try {
      parcelles = await Api.instance.parcelles();
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
      parcelles = [];
    }
    if (mounted) setState(() => loading = false);
  }

  String nomRegion(String? id) => regions.where((r) => r['id'] == id).firstOrNull?['nom'] as String? ?? 'Région non renseignée';

  @override
  Widget build(BuildContext context) {
    final surface = parcelles.fold<double>(0, (s, p) => s + (p['superficie'] as num).toDouble());
    final f = filtre.trim().toLowerCase();
    final liste = parcelles
        .where((p) => f.isEmpty ||
            [p['nom'], libelle(kCultures, p['culture']), p['ville'] ?? '', nomRegion(p['region'])].join(' ').toLowerCase().contains(f))
        .toList();

    return PageLayout(
      side: region == null ? null : CarteAgricole(region: region!, parcelles: parcelles, onRegion: (id) => setState(() => region = id)),
      children: [
        PageHead(
          kicker: 'Parcelles',
          title: 'Mes parcelles',
          lead: loading
              ? 'Chargement de vos parcelles.'
              : parcelles.isEmpty
                  ? 'Ajoutez votre première parcelle pour recevoir un calendrier et des conseils adaptés à votre région.'
                  : '${parcelles.length} parcelle${parcelles.length > 1 ? 's' : ''}, ${fmt(surface)} ha. Choisissez une parcelle pour voir sa région sur la carte.',
          action: FilledButton.icon(onPressed: () => _formulaire(), icon: const Icon(Icons.add, size: 18), label: const Text('Nouvelle parcelle')),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Filtrer par nom, culture ou ville'),
            onChanged: (v) => setState(() => filtre = v),
          ),
        ),
        if (loading)
          const Skeleton(height: 160)
        else if (liste.isEmpty)
          EmptyNote(parcelles.isEmpty ? 'Aucune parcelle pour le moment.' : 'Aucune parcelle ne correspond à ce filtre.')
        else
          LayoutBuilder(builder: (context, c) {
            final cols = (c.maxWidth / 300).floor().clamp(1, 3);
            final w = (c.maxWidth - (cols - 1) * 14) / cols;
            return Wrap(spacing: 14, runSpacing: 14, children: [for (final p in liste) SizedBox(width: w, child: _carte(p as Map<String, dynamic>))]);
          }),
      ],
    );
  }

  Widget _carte(Map<String, dynamic> p) {
    final sel = p['region'] != null && p['region'] == region;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: sel ? AppColors.green900 : AppColors.line, width: sel ? 2 : 1),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          onTap: p['region'] == null ? null : () => setState(() => region = p['region'] as String),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(p['nom'] as String, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                Kicker('${fmt(p['superficie'] as num)} ha'),
              ]),
              const SizedBox(height: 4),
              Text('${libelle(kCultures, p['culture'])}${p['ville'] != null ? ', ${p['ville']}' : ''}',
                  style: const TextStyle(fontSize: 13, color: AppColors.ink2)),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill(nomRegion(p['region'] as String?)),
                Pill('Sol ${libelle(kTypesSol, p['type_sol']).toLowerCase()}', bg: AppColors.ochre100, fg: AppColors.ochre900),
                Pill(libelle(kStatuts, p['statut']), bg: AppColors.surface3, fg: AppColors.ink2),
              ]),
            ]),
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
          child: Row(children: [
            TextButton(onPressed: () => _estimer(p), child: const Text('Estimer le rendement')),
            TextButton(onPressed: () => _formulaire(p), child: const Text('Modifier')),
            const Spacer(),
            IconButton(
              tooltip: 'Supprimer la parcelle',
              onPressed: () => _supprimer(p),
              icon: const Icon(Icons.delete_outline, color: AppColors.red700, size: 20),
            ),
          ]),
        ),
      ]),
    );
  }

  Future<T?> _fenetre<T>(Widget Function(BuildContext, StateSetter) builder) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    if (wide) {
      return showDialog<T>(
        context: context,
        builder: (ctx) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: StatefulBuilder(builder: (c, set) => SingleChildScrollView(padding: const EdgeInsets.all(24), child: builder(c, set))),
          ),
        ),
      );
    }
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => StatefulBuilder(
        builder: (c, set) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 22, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
          child: builder(c, set),
        ),
      ),
    );
  }

  Widget _titre(String t) => Padding(padding: const EdgeInsets.only(bottom: 18), child: Text(t, style: titleStyle(20)));

  void _formulaire([Map<String, dynamic>? p]) {
    final edit = p != null;
    final nom = TextEditingController(text: p?['nom'] as String? ?? '');
    final sup = TextEditingController(text: p == null ? '' : '${p['superficie']}');
    final ville = TextEditingController(text: p?['ville'] as String? ?? '');
    final lat = TextEditingController(text: p?['latitude']?.toString() ?? '');
    final lon = TextEditingController(text: p?['longitude']?.toString() ?? '');
    final desc = TextEditingController(text: p?['description'] as String? ?? '');
    var culture = (p?['culture'] as String?) ?? 'mais';
    var sol = (p?['type_sol'] as String?) ?? 'limoneux';
    var statut = (p?['statut'] as String?) ?? 'active';
    var reg = (p?['region'] as String?) ?? region ?? 'vallee';
    var err = '';
    var busy = false;
    final regionsTriees = [...regions]..sort((a, b) => (a['nom'] as String).compareTo(b['nom'] as String));

    _fenetre<void>((ctx, set) {
      Widget two(Widget a, Widget b) =>
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 12), Expanded(child: b)]);
      const gap = SizedBox(height: 14);

      Future<void> save() async {
        final s = double.tryParse(sup.text.replaceAll(',', '.'));
        if (nom.text.trim().isEmpty) return set(() => err = 'Indiquez le nom de la parcelle.');
        if (s == null || s <= 0) return set(() => err = 'Indiquez une surface supérieure à zéro.');
        set(() {
          err = '';
          busy = true;
        });
        final payload = {
          'nom': nom.text.trim(),
          'culture': culture,
          'superficie': s,
          'region': reg,
          'ville': ville.text.trim().isEmpty ? null : ville.text.trim(),
          'type_sol': sol,
          'statut': statut,
          'description': desc.text.trim().isEmpty ? null : desc.text.trim(),
          'latitude': double.tryParse(lat.text.replaceAll(',', '.')),
          'longitude': double.tryParse(lon.text.replaceAll(',', '.')),
        };
        try {
          await Api.instance.saveParcelle(payload, id: p?['id'] as int?);
          if (!ctx.mounted) return;
          Navigator.of(ctx).pop();
          if (!mounted) return;
          showToast(context, edit ? 'Parcelle enregistrée.' : 'Parcelle ajoutée.');
          region = reg;
          await _charger();
        } on ApiException catch (e) {
          set(() {
            err = e.message;
            busy = false;
          });
        }
      }

      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _titre(edit ? 'Modifier la parcelle' : 'Nouvelle parcelle'),
        TextField(controller: nom, maxLength: 150, decoration: const InputDecoration(labelText: 'Nom de la parcelle', counterText: '')),
        gap,
        two(
          LabeledDropdown<String>(label: 'Culture', value: culture, items: kCultures, onChanged: (v) => set(() => culture = v)),
          TextField(
              controller: sup,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Surface (ha)')),
        ),
        gap,
        two(
          LabeledDropdown<String>(
              label: 'Région',
              value: reg,
              items: {for (final r in regionsTriees) r['id'] as String: r['nom'] as String},
              onChanged: (v) => set(() => reg = v)),
          TextField(controller: ville, maxLength: 100, decoration: const InputDecoration(labelText: 'Localité', counterText: '')),
        ),
        gap,
        two(
          LabeledDropdown<String>(label: 'Type de sol', value: sol, items: kTypesSol, onChanged: (v) => set(() => sol = v)),
          LabeledDropdown<String>(label: 'Statut', value: statut, items: kStatuts, onChanged: (v) => set(() => statut = v)),
        ),
        gap,
        two(
          TextField(
              controller: lat,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'Latitude (facultatif)')),
          TextField(
              controller: lon,
              keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
              decoration: const InputDecoration(labelText: 'Longitude (facultatif)')),
        ),
        gap,
        TextField(controller: desc, minLines: 2, maxLines: 4, decoration: const InputDecoration(labelText: 'Notes')),
        if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err, style: const TextStyle(color: AppColors.red700, fontSize: 13))),
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Annuler')),
          const SizedBox(width: 10),
          BusyButton(label: edit ? 'Enregistrer' : 'Ajouter la parcelle', busy: busy, onPressed: save),
        ]),
      ]);
    });
  }

  void _supprimer(Map<String, dynamic> p) {
    var busy = false;
    _fenetre<void>((ctx, set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          _titre('Supprimer la parcelle'),
          Text.rich(TextSpan(children: [
            const TextSpan(text: 'La parcelle '),
            TextSpan(text: p['nom'] as String, style: const TextStyle(fontWeight: FontWeight.w700)),
            const TextSpan(text: ' et ses estimations seront supprimées. Cette action est définitive.'),
          ]), style: const TextStyle(fontSize: 14, height: 1.45)),
          const SizedBox(height: 22),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Annuler')),
            const SizedBox(width: 10),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.red700),
              onPressed: busy
                  ? null
                  : () async {
                      set(() => busy = true);
                      try {
                        await Api.instance.deleteParcelle(p['id'] as int);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (!mounted) return;
                        showToast(context, 'Parcelle supprimée.');
                        await _charger();
                      } on ApiException catch (e) {
                        if (mounted) showToast(context, e.message, error: true);
                        set(() => busy = false);
                      }
                    },
              child: const Text('Supprimer'),
            ),
          ]),
        ]));
  }

  Future<void> _estimer(Map<String, dynamic> p) async {
    var pluie = 1200;
    var temp = 28;
    try {
      final f = await Api.instance.region(p['region'] as String);
      pluie = (f['pluie_normale_mm'] as List).fold<int>(0, (a, b) => a + (b as num).toInt());
      final m = f['meteo'];
      if (m != null) temp = (((m['temperature_max'] as num) + (m['temperature_min'] as num)) / 2).round();
    } catch (_) {}
    if (!mounted) return;
    final cPluie = TextEditingController(text: '$pluie');
    final cTemp = TextEditingController(text: '$temp');
    final cEngrais = TextEditingController(text: '100');
    Map<String, dynamic>? res;
    var busy = false;
    _fenetre<void>((ctx, set) {
      Future<void> calculer() async {
        set(() => busy = true);
        try {
          final r = await Api.instance.predict({
            'culture': p['culture'],
            'superficie': p['superficie'],
            'type_sol': p['type_sol'],
            'parcelle_id': p['id'],
            'pluviometrie': double.tryParse(cPluie.text) ?? pluie,
            'temperature': double.tryParse(cTemp.text) ?? temp,
            'engrais_kg': double.tryParse(cEngrais.text) ?? 0,
          });
          set(() => res = r);
        } on ApiException catch (e) {
          if (mounted) showToast(context, e.message, error: true);
        }
        set(() => busy = false);
      }

      Widget champ(TextEditingController c, String l) =>
          TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: l));
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        _titre('Estimer le rendement, ${p['nom']}'),
        Text('${libelle(kCultures, p['culture'])}, ${fmt(p['superficie'] as num)} ha. Valeurs proposées à partir des normales de votre région. Modifiez-les si vous avez vos propres relevés.',
            style: const TextStyle(fontSize: 13, color: AppColors.muted, height: 1.45)),
        const SizedBox(height: 16),
        champ(cPluie, 'Pluie sur la campagne (mm)'),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: champ(cTemp, 'Température moyenne (°C)')),
          const SizedBox(width: 12),
          Expanded(child: champ(cEngrais, 'Engrais apporté (kg/ha)')),
        ]),
        if (res != null) ...[
          const SizedBox(height: 16),
          AlertBox(
            tone: AlertTone.green,
            title:
                '${fmt(res!['rendement_predit'] as num, 2)} t/ha, soit environ ${fmt((res!['rendement_predit'] as num) * (p['superficie'] as num))} t sur la parcelle',
            text: 'Indice de confiance : ${fmt((res!['confiance'] as num?) ?? 0, 0)} %. Estimation indicative, à comparer avec vos récoltes passées.',
          ),
        ],
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          OutlinedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Fermer')),
          const SizedBox(width: 10),
          BusyButton(label: 'Calculer', busy: busy, onPressed: calculer),
        ]),
      ]);
    });
  }
}

