import 'package:flutter/material.dart';

import '../data/referentiels.dart';
import '../theme.dart';
import 'common.dart';

/// Grille du calendrier cultural d'une région : saisons, semis et récoltes sur 12 mois.
class CalendrierGrid extends StatelessWidget {
  final Map<String, dynamic> fiche;
  const CalendrierGrid({super.key, required this.fiche});

  static const double _label = 150;
  static const double _rowH = 34;

  @override
  Widget build(BuildContext context) {
    final mois = DateTime.now().month; // 1 à 12
    final lignes = (fiche['calendrier'] as List).cast<Map<String, dynamic>>();
    final saisons = (fiche['saisons_par_mois'] as List).cast<Map<String, dynamic>>();

    return LayoutBuilder(builder: (context, c) {
      final width = c.maxWidth < 640 ? 640.0 : c.maxWidth;
      final col = (width - _label) / 12;

      Widget row({required Widget label, required List<Widget> cells, double height = _rowH, bool line = true}) => Container(
            height: height,
            decoration: line ? const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line2))) : null,
            child: Stack(children: [
              Positioned(
                left: _label + (mois - 1) * col,
                width: col,
                top: 0,
                bottom: 0,
                child: const ColoredBox(color: Color(0xFFF1EEE4)),
              ),
              Positioned(left: 0, width: _label - 8, top: 0, bottom: 0, child: Align(alignment: Alignment.centerLeft, child: label)),
              ...cells,
            ]),
          );

      final head = row(
        line: false,
        height: 26,
        label: const SizedBox(),
        cells: [
          for (var i = 0; i < 12; i++)
            Positioned(
              left: _label + i * col,
              width: col,
              top: 0,
              bottom: 0,
              child: Center(
                child: Text(kMois[i],
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: i + 1 == mois ? FontWeight.w700 : FontWeight.w500,
                        color: i + 1 == mois ? AppColors.green900 : AppColors.muted)),
              ),
            ),
        ],
      );

      final band = row(
        height: 30,
        label: const Kicker('Saisons'),
        cells: [
          for (final s in saisons)
            Positioned(
              left: _label + (s['mois'] as int) * col - col + 1,
              width: col - 2,
              top: 9,
              height: 12,
              child: Tooltip(
                message: '${capitalize(kMoisLong[(s['mois'] as int) - 1])} : ${s['libelle']}',
                child: Container(decoration: BoxDecoration(color: kEtats[s['etat']]!.fond, borderRadius: BorderRadius.circular(3))),
              ),
            ),
        ],
      );

      final rows = [
        for (final l in lignes)
          row(
            label: Text(l['culture'] as String, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.ink), overflow: TextOverflow.ellipsis),
            cells: [
              for (final p in (l['phases'] as List).cast<Map<String, dynamic>>())
                Positioned(
                  left: _label + ((p['debut'] as int) - 1) * col + 2,
                  width: ((p['fin'] as int) - (p['debut'] as int) + 1) * col - 4,
                  top: 7,
                  bottom: 7,
                  child: Tooltip(
                    message:
                        '${p['type'] == 'semis' ? 'Semis ou plantation' : 'Récolte'} : ${kMoisLong[(p['debut'] as int) - 1]} à ${kMoisLong[(p['fin'] as int) - 1]}',
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: p['type'] == 'semis' ? AppColors.green700 : AppColors.ochre500,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: (p['fin'] as int) > (p['debut'] as int)
                          ? Text(p['type'] == 'semis' ? 'Semis' : 'Récolte',
                              style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: p['type'] == 'semis' ? Colors.white : AppColors.ink))
                          : null,
                    ),
                  ),
                ),
            ],
          ),
      ];

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: width, child: Column(children: [head, band, ...rows])),
      );
    });
  }
}

class LegendeCalendrier extends StatelessWidget {
  const LegendeCalendrier({super.key});
  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String l, {bool border = false}) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                  color: c, borderRadius: BorderRadius.circular(3), border: border ? Border.all(color: AppColors.line) : null)),
          const SizedBox(width: 6),
          Text(l, style: const TextStyle(fontSize: 12, color: AppColors.ink2)),
        ]);
    return Wrap(spacing: 14, runSpacing: 6, children: [
      item(AppColors.green700, 'Semis ou plantation'),
      item(AppColors.ochre500, 'Récolte'),
      item(const Color(0xFFF1EEE4), 'Mois en cours', border: true),
    ]);
  }
}
