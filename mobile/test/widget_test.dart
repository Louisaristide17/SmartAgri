import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:smartagri/data/referentiels.dart';

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  test('nombres au format français', () {
    expect(fmt(1234.5), '1 234,5');
    expect(fmt(12.0), '12');
    expect(fmt(3.456, 2), '3,46');
    expect(fmt(null), 'n.d.');
  });

  test('travaux du moment tirés du calendrier', () {
    final m = DateTime.now().month;
    final fiche = {
      'calendrier': [
        {
          'culture': 'Maïs, 1er cycle',
          'phases': [
            {'debut': m, 'fin': m, 'type': 'semis'},
          ],
        },
      ],
    };
    final parcelles = [
      {'id': 1, 'nom': 'Champ nord', 'culture': 'mais', 'superficie': 2, 'region': 'vallee', 'statut': 'active'},
      {'id': 2, 'nom': 'Jachère', 'culture': 'mais', 'superficie': 1, 'region': 'vallee', 'statut': 'en_repos'},
    ];
    final t = travauxAPrevoir(parcelles, {'vallee': fiche});
    expect(t, hasLength(1));
    expect(t.first.enCours, isTrue);
    expect(t.first.titre, 'Semis ou plantation : maïs, 1er cycle');
  });
}
