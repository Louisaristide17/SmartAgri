import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Référentiels d'affichage, identiques à l'interface web.

const Map<String, String> kCultures = {
  'mais': 'Maïs',
  'riz': 'Riz',
  'arachide': 'Arachide',
  'sorgho': 'Sorgho',
  'mil': 'Mil',
  'coton': 'Coton',
  'manioc': 'Manioc',
  'igname': 'Igname',
  'cacao': 'Cacao',
  'cafe': 'Café',
  'anacarde': 'Anacarde',
  'hevea': 'Hévéa',
  'banane': 'Banane plantain',
  'maraichage': 'Maraîchage',
  'niebe': 'Niébé',
};

/// Mots qui relient la culture d'une parcelle aux lignes du calendrier cultural.
const Map<String, List<String>> kCultureCalendrier = {
  'mais': ['Maïs'],
  'riz': ['Riz'],
  'arachide': ['Arachide'],
  'sorgho': ['Sorgho'],
  'mil': ['mil', 'Sorgho et mil'],
  'coton': ['Coton'],
  'manioc': ['Manioc'],
  'igname': ['Igname'],
  'cacao': ['Cacao'],
  'cafe': ['Café'],
  'anacarde': ['Anacarde'],
  'banane': ['Banane'],
  'maraichage': ['Maraîchage', 'Oignon'],
  'hevea': [],
  'niebe': [],
};

const Map<String, String> kTypesSol = {
  'sableux': 'Sableux',
  'argileux': 'Argileux',
  'limoneux': 'Limoneux',
  'lateritique': 'Latéritique',
};

const Map<String, String> kStatuts = {'active': 'En culture', 'en_repos': 'En repos', 'recoltee': 'Récoltée'};

const Map<String, String> kProfils = {
  'agriculteur': 'Exploitant',
  'cooperative': 'Coopérative',
  'conseiller': 'Conseiller agricole',
  'chercheur': 'Chercheur',
};

const List<String> kMois = ['Janv.', 'Févr.', 'Mars', 'Avr.', 'Mai', 'Juin', 'Juil.', 'Août', 'Sept.', 'Oct.', 'Nov.', 'Déc.'];
const List<String> kMoisLong = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];

const List<String> kPeriodesCourtes = ['Mars - juin', 'Juil. - août', 'Sept. - nov.', 'Déc. - févr.'];
const List<String> kPeriodes = ['De mars à juin', 'Juillet et août', 'De septembre à novembre', 'De décembre à février'];

/// Couleur de fond, couleur du texte et libellé.
class Teinte {
  final Color fond;
  final Color texte;
  final String libelle;
  const Teinte(this.fond, this.texte, this.libelle);
}

const Map<String, Teinte> kEtats = {
  'P': Teinte(Color(0xFF2F6B4F), Colors.white, 'Saison des pluies'),
  'p': Teinte(Color(0xFF9CC5AC), Color(0xFF17352A), 'Pluies modérées'),
  's': Teinte(Color(0xFFE9D6AC), Color(0xFF3B2A12), 'Petite saison sèche'),
  'S': Teinte(Color(0xFFC98D45), Color(0xFF1C2420), 'Saison sèche'),
};

const Map<String, Teinte> kSolsCarte = {
  'F': Teinte(Color(0xFF8E3B23), Colors.white, 'Ferrallitiques fortement désaturés'),
  'M': Teinte(Color(0xFFCF8452), Color(0xFF1C2420), 'Ferrallitiques moyennement désaturés'),
  'T': Teinte(Color(0xFFEBCB96), Color(0xFF1C2420), 'Ferrugineux tropicaux'),
};

const Map<String, Teinte> kVerdicts = {
  'favorable': Teinte(Color(0xFF2F6B4F), Colors.white, 'Favorable pour semer'),
  'arrosage': Teinte(Color(0xFFE2C48B), Color(0xFF3B2A12), 'Possible avec arrosage'),
  'deconseille': Teinte(Color(0xFFA8552F), Colors.white, 'Déconseillé sans irrigation'),
  'inconnu': Teinte(Color(0xFFD6D1C2), Color(0xFF1C2420), 'Météo indisponible'),
};

/// Nombre au format français : 1 234,5.
String fmt(num? v, [int digits = 1]) {
  if (v == null) return 'n.d.';
  final f = NumberFormat.decimalPatternDigits(locale: 'fr_FR', decimalDigits: digits);
  var s = f.format(v);
  if (digits > 0 && s.contains(',')) {
    s = s.replaceFirst(RegExp(r',?0+$'), '');
  }
  return s.replaceAll(' ', ' ').replaceAll(' ', ' ');
}

String libelle(Map<String, String> ref, String? key) => ref[key] ?? key ?? '';

String capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String todayLabel() => capitalize(DateFormat('EEEE d MMMM y', 'fr_FR').format(DateTime.now()));

String dayLabel(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  final now = DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) return "Auj.";
  return capitalize(DateFormat('E d', 'fr_FR').format(d).replaceAll('.', ''));
}

IconData weatherIcon(int? code) {
  if (code == null) return Icons.cloud_outlined;
  if (code <= 1) return Icons.wb_sunny_outlined;
  if (code <= 48) return Icons.cloud_outlined;
  if (code >= 95) return Icons.thunderstorm_outlined;
  return Icons.water_drop_outlined;
}

String weatherLabel(int? code) {
  if (code == null) return '';
  if (code == 0) return 'Ciel dégagé';
  if (code <= 2) return 'Peu nuageux';
  if (code <= 3) return 'Couvert';
  if (code <= 48) return 'Brumeux';
  if (code <= 67) return 'Pluie';
  if (code <= 82) return 'Averses';
  return 'Orages';
}

/// Lignes du calendrier cultural qui concernent la culture d'une parcelle.
List<Map<String, dynamic>> lignesCalendrier(Map<String, dynamic> fiche, String culture) {
  final mots = kCultureCalendrier[culture] ?? const [];
  return (fiche['calendrier'] as List)
      .cast<Map<String, dynamic>>()
      .where((c) => mots.any((m) => (c['culture'] as String).toLowerCase().contains(m.toLowerCase())))
      .toList();
}

class Travail {
  final Map<String, dynamic> parcelle;
  final String type;
  final String titre;
  final String quand;
  final bool enCours;
  Travail(this.parcelle, this.type, this.titre, this.quand, this.enCours);
}

/// Semis et récoltes à prévoir sur le mois en cours et le suivant.
List<Travail> travauxAPrevoir(List<dynamic> parcelles, Map<String, Map<String, dynamic>> fiches) {
  final m = DateTime.now().month;
  final suivant = (m % 12) + 1;
  final out = <Travail>[];
  for (final p in parcelles.cast<Map<String, dynamic>>()) {
    if (p['statut'] == 'en_repos') continue;
    final fiche = fiches[p['region']];
    if (fiche == null) continue;
    for (final ligne in lignesCalendrier(fiche, p['culture'] as String)) {
      for (final ph in (ligne['phases'] as List).cast<Map<String, dynamic>>()) {
        final debut = ph['debut'] as int, fin = ph['fin'] as int;
        final enCours = m >= debut && m <= fin;
        final aVenir = !enCours && suivant == debut;
        if (!enCours && !aVenir) continue;
        final semis = ph['type'] == 'semis';
        out.add(Travail(
          p,
          ph['type'] as String,
          '${semis ? 'Semis ou plantation' : 'Récolte'} : ${(ligne['culture'] as String).toLowerCase()}',
          debut == fin ? 'en ${kMoisLong[debut - 1]}' : 'de ${kMoisLong[debut - 1]} à ${kMoisLong[fin - 1]}',
          enCours,
        ));
      }
    }
  }
  out.sort((a, b) => (b.enCours ? 1 : 0) - (a.enCours ? 1 : 0));
  return out;
}
