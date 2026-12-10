import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../data/carte_data.dart';
import '../data/referentiels.dart';
import '../services/api.dart';
import '../theme.dart';
import 'common.dart';

enum ModeCarte { saisons, sols, meteo }

/// Contours des districts, lus une seule fois.
final Map<String, Path> _paths = {for (final e in kDistricts.entries) e.key: _parsePath(e.value.path)};

Path _parsePath(String d) {
  final path = Path();
  final re = RegExp(r'([MLZ])\s*([-\d.]+)?\s*([-\d.]+)?');
  for (final m in re.allMatches(d)) {
    switch (m.group(1)) {
      case 'M':
        path.moveTo(double.parse(m.group(2)!), double.parse(m.group(3)!));
      case 'L':
        path.lineTo(double.parse(m.group(2)!), double.parse(m.group(3)!));
      case 'Z':
        path.close();
    }
  }
  return path;
}

Offset projeter(double lat, double lon) => Offset((lon - kProjMinLon) * kProjScale, (kProjMaxLat - lat) * kProjScale);

/// Carte agricole interactive de la Côte d'Ivoire avec la fiche de la région choisie.
/// Trois affichages : saisons de la période choisie, types de sols, météo du jour.
class CarteAgricole extends StatefulWidget {
  final String region;
  final List<dynamic> parcelles;
  final ValueChanged<String> onRegion;
  const CarteAgricole({super.key, required this.region, required this.onRegion, this.parcelles = const []});

  @override
  State<CarteAgricole> createState() => _CarteAgricoleState();
}

class _CarteAgricoleState extends State<CarteAgricole> {
  ModeCarte mode = ModeCarte.saisons;
  int? periode;
  int? periodeCourante;
  Map<String, dynamic>? data;
  Map<String, Map<String, dynamic>>? meteo;
  bool meteoErreur = false;
  String? erreur;
  String? survol;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final now = await Api.instance.regions();
      if (!mounted) return;
      setState(() {
        data = now;
        periodeCourante = now['periode']['code'] as int;
        periode = periodeCourante;
      });
    } catch (e) {
      if (mounted) setState(() => erreur = e.toString());
      return;
    }
    try {
      final m = await Api.instance.meteoRegions();
      if (!mounted) return;
      setState(() => meteo = {for (final r in (m['regions'] as List)) r['id'] as String: r as Map<String, dynamic>});
    } catch (_) {
      if (mounted) setState(() => meteoErreur = true);
    }
  }

  Future<void> _setPeriode(int p) async {
    setState(() => periode = p);
    try {
      final d = await Api.instance.regions(p);
      if (mounted && periode == p) setState(() => data = d);
    } catch (e) {
      if (mounted) showToast(context, e.toString(), error: true);
    }
  }

  Map<String, dynamic>? info(String id) =>
      (data!['regions'] as List).cast<Map<String, dynamic>>().where((r) => r['id'] == id).firstOrNull;

  Teinte couleur(Map<String, dynamic> r) {
    switch (mode) {
      case ModeCarte.sols:
        return kSolsCarte[r['sol']['code']]!;
      case ModeCarte.meteo:
        final m = meteo?[r['id']];
        return kVerdicts[m == null ? 'inconnu' : m['verdict']['code']]!;
      case ModeCarte.saisons:
        return kEtats[r['periode']['etat']]!;
    }
  }

  List<Teinte> legende() => switch (mode) {
        ModeCarte.sols => ['F', 'M', 'T'].map((k) => kSolsCarte[k]!).toList(),
        ModeCarte.meteo => ['favorable', 'arrosage', 'deconseille'].map((k) => kVerdicts[k]!).toList(),
        ModeCarte.saisons => ['P', 'p', 's', 'S'].map((k) => kEtats[k]!).toList(),
      };

  @override
  Widget build(BuildContext context) {
    if (erreur != null) return EmptyNote(erreur!);
    if (data == null) return const Panel(child: Skeleton(height: 420));
    final r = info(widget.region) ?? info('vallee')!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _carte(),
      const SizedBox(height: 16),
      _fiche(r),
    ]);
  }

  Widget _carte() {
    final regions = (data!['regions'] as List).cast<Map<String, dynamic>>();
    final couleurs = {for (final r in regions) r['id'] as String: couleur(r)};
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 10, spacing: 10, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Carte agricole', style: titleStyle(16)),
            const SizedBox(height: 2),
            const Kicker("Côte d'Ivoire, 12 districts"),
          ]),
          _Segmented<ModeCarte>(
            value: mode,
            items: const {ModeCarte.saisons: 'Saisons', ModeCarte.sols: 'Sols', ModeCarte.meteo: 'Météo du jour'},
            onChanged: (m) => setState(() => mode = m),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: _PeriodeButton(label: kPeriodesCourtes[i], selected: i == periode, courante: i == periodeCourante, onTap: () => _setPeriode(i))),
          ],
        ]),
        const SizedBox(height: 12),
        AspectRatio(
          aspectRatio: kCarteWidth / kCarteHeight,
          child: LayoutBuilder(builder: (context, c) {
            final scale = c.maxWidth / kCarteWidth;
            String? hit(Offset local) {
              final p = local / scale;
              for (final e in _paths.entries) {
                if (e.value.contains(p)) return e.key;
              }
              return null;
            }

            return MouseRegion(
              cursor: survol != null ? SystemMouseCursors.click : MouseCursor.defer,
              onHover: (ev) {
                final h = hit(ev.localPosition);
                if (h != survol) setState(() => survol = h);
              },
              onExit: (_) => setState(() => survol = null),
              child: GestureDetector(
                onTapUp: (ev) {
                  final id = hit(ev.localPosition);
                  if (id != null) widget.onRegion(id);
                },
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(
                    child: Semantics(
                      label: "Carte des districts de Côte d'Ivoire. Région sélectionnée : ${info(widget.region)?['nom'] ?? ''}",
                      child: CustomPaint(
                        painter: _CartePainter(
                          couleurs: couleurs,
                          selection: widget.region,
                          survol: survol,
                          parcelles: widget.parcelles,
                        ),
                      ),
                    ),
                  ),
                  if (survol != null && survol != widget.region)
                    Positioned(
                      left: kDistricts[survol]!.labelX * scale,
                      top: kDistricts[survol]!.labelY * scale,
                      child: FractionalTranslation(
                        translation: const Offset(-0.5, -1.6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                          decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(6)),
                          child: Text(info(survol!)?['nom'] ?? '',
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ),
                ]),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 8, children: [
          for (final t in legende())
            Row(mainAxisSize: MainAxisSize.min, children: [
              Swatch(t.fond),
              const SizedBox(width: 6),
              Text(t.libelle, style: const TextStyle(fontSize: 12, color: AppColors.ink2)),
            ]),
        ]),
      ]),
    );
  }

  Widget _fiche(Map<String, dynamic> r) {
    final etat = kEtats[r['periode']['etat']]!;
    final sol = kSolsCarte[r['sol']['code']]!;
    final regions = [...(data!['regions'] as List).cast<Map<String, dynamic>>()]
      ..sort((a, b) => (a['nom'] as String).compareTo(b['nom'] as String));
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Kicker('Région sélectionnée'),
              const SizedBox(height: 4),
              Text(r['nom'] as String, style: titleStyle(20)),
            ]),
          ),
          SizedBox(
            width: 170,
            child: DropdownButtonFormField<String>(
              key: ValueKey(widget.region),
              initialValue: r['id'] as String,
              isExpanded: true,
              isDense: true,
              decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
              style: const TextStyle(fontSize: 13, color: AppColors.ink),
              items: [for (final x in regions) DropdownMenuItem(value: x['id'] as String, child: Text(x['nom'] as String, overflow: TextOverflow.ellipsis))],
              onChanged: (v) {
                if (v != null) widget.onRegion(v);
              },
            ),
          ),
        ]),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, c) {
          final w = (c.maxWidth - 12) / 2;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            SizedBox(width: w, child: Fact.text('Chef-lieu', r['chef_lieu'] as String)),
            SizedBox(width: w, child: Fact.text('Zone climatique', r['zone']['nom'] as String)),
            SizedBox(width: w, child: Fact.text('Pluies annuelles', r['pluie_annuelle'] as String)),
            SizedBox(
              width: w,
              child: Fact(
                'Sol dominant',
                Row(children: [
                  Swatch(sol.fond),
                  const SizedBox(width: 6),
                  Flexible(child: Text(r['sol']['court'] as String, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
                ]),
              ),
            ),
          ]);
        }),
        const SizedBox(height: 14),
        _blocMeteo(r),
        const SizedBox(height: 14),
        Text.rich(TextSpan(children: [
          TextSpan(text: '${r['sol']['nom']}. ', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
          TextSpan(text: r['sol']['description'] as String),
        ]), style: const TextStyle(fontSize: 13, color: AppColors.ink2, height: 1.45)),
        const SizedBox(height: 12),
        const Divider(),
        const SizedBox(height: 12),
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
          Text(r['periode']['libelle'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
          Pill.teinte(r['periode']['saison'] as String, etat),
        ]),
        const SizedBox(height: 10),
        const Kicker('Cultures et travaux possibles'),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [for (final c in (r['cultures_possibles'] as List)) TagChip(c as String)]),
      ]),
    );
  }

  Widget _blocMeteo(Map<String, dynamic> r) {
    Widget box(List<Widget> children) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: AppColors.surface3, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.line2)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        );
    const titre = TextStyle(fontWeight: FontWeight.w600, fontSize: 14);
    if (meteoErreur) {
      return box(const [Text('Météo du jour', style: titre), SizedBox(height: 4), Text('Service météo indisponible pour le moment.', style: TextStyle(fontSize: 13, color: AppColors.muted))]);
    }
    final m = meteo?[r['id']];
    if (m == null) return box(const [Text('Météo du jour', style: titre), SizedBox(height: 8), Skeleton(height: 40)]);
    final v = kVerdicts[m['verdict']['code']]!;
    final sol = m['humidite_sol_pct'] as num?;
    Widget cell(String k, String val) => Expanded(child: Fact.text(k, val));
    return box([
      Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 8, children: [
        Text('Météo du jour à ${r['chef_lieu']}', style: titre),
        Pill.teinte(m['verdict']['libelle'] as String, v),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        cell('Temp.', '${(m['temperature_max'] as num).round()}° / ${(m['temperature_min'] as num).round()}°'),
        cell('Pluie', '${fmt(m['pluie_du_jour_mm'] as num)} mm'),
        cell('Sol', sol == null ? 'n.d.' : '${fmt(sol, 0)} %'),
        cell('7 jours', '${fmt(m['pluie_7j_prevus_mm'] as num, 0)} mm'),
      ]),
      const SizedBox(height: 10),
      Text(m['verdict']['explication'] as String, style: const TextStyle(fontSize: 13, color: AppColors.ink2, height: 1.4)),
    ]);
  }
}

class _CartePainter extends CustomPainter {
  final Map<String, Teinte> couleurs;
  final String selection;
  final String? survol;
  final List<dynamic> parcelles;
  _CartePainter({required this.couleurs, required this.selection, required this.survol, required this.parcelles});

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / kCarteWidth;
    canvas.save();
    canvas.scale(scale);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white
      ..strokeWidth = 1.2 / scale.clamp(0.6, 2)
      ..strokeJoin = StrokeJoin.round;
    for (final e in _paths.entries) {
      final t = couleurs[e.key];
      if (t == null) continue;
      var fill = t.fond;
      if (e.key == survol && e.key != selection) fill = Color.lerp(fill, Colors.black, 0.08)!;
      canvas.drawPath(e.value, Paint()..color = fill);
      canvas.drawPath(e.value, stroke);
    }
    final sel = _paths[selection];
    if (sel != null) {
      canvas.drawPath(
          sel,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = AppColors.green900
            ..strokeWidth = 2.6
            ..strokeJoin = StrokeJoin.round);
    }

    // Noms des districts
    for (final e in kDistricts.entries) {
      final t = couleurs[e.key];
      if (t == null) continue;
      final d = e.value;
      final style = GoogleFonts.inter(
        fontSize: 10.5,
        height: 1.15,
        color: t.texte,
        fontWeight: e.key == selection ? FontWeight.w700 : FontWeight.w500,
      );
      final tp = TextPainter(text: TextSpan(text: d.label.join('\n'), style: style), textAlign: TextAlign.center, textDirection: TextDirection.ltr)
        ..layout();
      final dy = d.label.length == 1 ? tp.height * 0.75 : tp.height / 2 + 3;
      tp.paint(canvas, Offset(d.labelX - tp.width / 2, d.labelY - dy));
    }

    // Villes repères
    final ink = Paint()..color = AppColors.ink;
    final white = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final abj = Offset(kAbidjan[0], kAbidjan[1]);
    canvas.drawCircle(abj, 3.5, ink);
    canvas.drawCircle(abj, 3.5, white);
    final yam = Rect.fromCenter(center: Offset(kYamoussoukro[0], kYamoussoukro[1]), width: 7, height: 7);
    canvas.drawRect(yam, ink);
    canvas.drawRect(yam, white);
    void ville(String nom, Offset at) {
      final tp = TextPainter(
          text: TextSpan(text: nom, style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.ink)),
          textDirection: TextDirection.ltr)
        ..layout();
      tp.paint(canvas, at.translate(0, -tp.height * 0.8));
    }

    ville('Abidjan', abj.translate(6, -6));
    ville('Yamoussoukro', Offset(kYamoussoukro[0] + 7, kYamoussoukro[1] + 12));

    // Parcelles de l'utilisateur
    final fond = Paint()..color = AppColors.bg;
    final bord = Paint()
      ..color = AppColors.green900
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (var i = 0; i < parcelles.length; i++) {
      final p = parcelles[i] as Map<String, dynamic>;
      Offset? xy;
      if (p['latitude'] != null && p['longitude'] != null) {
        xy = projeter((p['latitude'] as num).toDouble(), (p['longitude'] as num).toDouble());
      } else if (kDistricts[p['region']] != null) {
        final d = kDistricts[p['region']]!;
        xy = Offset(d.labelX + (i % 3) * 7 - 7, d.labelY + 14 + (i ~/ 3) * 7);
      }
      if (xy == null) continue;
      canvas.drawCircle(xy, 4.5, fond);
      canvas.drawCircle(xy, 4.5, bord);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CartePainter old) =>
      old.couleurs != couleurs || old.selection != selection || old.survol != survol || old.parcelles != parcelles;
}

class _Segmented<T> extends StatelessWidget {
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;
  const _Segmented({required this.value, required this.items, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: const Color(0xFFF1EEE6), borderRadius: BorderRadius.circular(9)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final e in items.entries)
            Semantics(
              button: true,
              selected: e.key == value,
              child: InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: () => onChanged(e.key),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 34),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: e.key == value
                      ? BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(7),
                          boxShadow: const [BoxShadow(color: Color(0x2617352A), blurRadius: 2, offset: Offset(0, 1))])
                      : null,
                  child: Text(e.value,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: e.key == value ? FontWeight.w600 : FontWeight.w500,
                          color: e.key == value ? AppColors.green900 : AppColors.ink2)),
                ),
              ),
            ),
        ]),
      );
}

class _PeriodeButton extends StatelessWidget {
  final String label;
  final bool selected;
  final bool courante;
  final VoidCallback onTap;
  const _PeriodeButton({required this.label, required this.selected, required this.courante, required this.onTap});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: courante ? 'Période en cours' : '',
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? AppColors.green900 : Colors.white,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8), side: BorderSide(color: selected ? AppColors.green900 : AppColors.field)),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 40),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                child: Text(label,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: selected ? Colors.white : const Color(0xFF2F3A34))),
              ),
            ),
          ),
        ),
      );
}
