"""
Référentiel agro-climatique de la Côte d'Ivoire, par district.

Chaque district est rattaché à une zone climatique (Nord, Centre, Sud, Ouest
montagneux) qui fixe ses saisons, ses cultures par période et son calendrier
cultural, et à un type de sol dominant.

Les données agronomiques sont indicatives. Elles doivent être validées et
complétées avec les références de l'ANADER, du CNRA et de la SODEXAM avant
une utilisation en production.
"""
from datetime import date

# Codes d'état saisonnier : P = saison des pluies, p = pluies modérées,
# s = petite saison sèche, S = grande saison sèche.
ETATS_SAISON = {
    "P": "Saison des pluies",
    "p": "Pluies modérées",
    "s": "Petite saison sèche",
    "S": "Saison sèche",
}

# Les quatre périodes affichées sur la carte (mois inclus).
PERIODES = [
    {"code": 0, "libelle": "De mars à juin", "mois": [3, 4, 5, 6]},
    {"code": 1, "libelle": "Juillet et août", "mois": [7, 8]},
    {"code": 2, "libelle": "De septembre à novembre", "mois": [9, 10, 11]},
    {"code": 3, "libelle": "De décembre à février", "mois": [12, 1, 2]},
]

# Seuils d'humidité du sol (en % volumique, couche 3 à 9 cm) par type de sol :
# au-dessus de "favorable", semis pluvial possible si la pluie suit ;
# au-dessus de "arrosage", semis possible avec un apport d'eau.
SOLS = {
    "F": {
        "nom": "Sols ferrallitiques fortement désaturés",
        "court": "Ferrallitique",
        "description": "Profonds et acides, pauvres en éléments nutritifs. La fertilité s'entretient par la matière organique. Adaptés au cacao, au café, à l'hévéa et au palmier.",
        "seuil_favorable": 25, "seuil_arrosage": 15,
    },
    "M": {
        "nom": "Sols ferrallitiques moyennement désaturés",
        "court": "Ferrallitique de transition",
        "description": "Sols de la transition forêt-savane, moins acides, parfois gravillonnaires. Bons pour l'igname, le maïs, l'arachide et l'anacarde.",
        "seuil_favorable": 22, "seuil_arrosage": 13,
    },
    "T": {
        "nom": "Sols ferrugineux tropicaux",
        "court": "Ferrugineux",
        "description": "Sableux à sablo-argileux, ils retiennent peu l'eau et s'érodent vite. Adaptés au coton, au maïs, au sorgho et au mil, avec des cordons pierreux.",
        "seuil_favorable": 18, "seuil_arrosage": 10,
    },
}

# Districts : chef-lieu et coordonnées utilisées pour la météo.
REGIONS = {
    "savanes":      {"nom": "Savanes", "chef_lieu": "Korhogo", "lat": 9.458, "lon": -5.630, "zone": "N", "sol": "T", "pluie_annuelle": "1 100 à 1 300 mm"},
    "denguele":     {"nom": "Denguélé", "chef_lieu": "Odienné", "lat": 9.510, "lon": -7.565, "zone": "N", "sol": "T", "pluie_annuelle": "1 300 à 1 500 mm"},
    "zanzan":       {"nom": "Zanzan", "chef_lieu": "Bondoukou", "lat": 8.040, "lon": -2.800, "zone": "N", "sol": "M", "pluie_annuelle": "1 000 à 1 200 mm"},
    "woroba":       {"nom": "Woroba", "chef_lieu": "Séguéla", "lat": 7.961, "lon": -6.673, "zone": "N", "sol": "M", "pluie_annuelle": "1 200 à 1 400 mm"},
    "vallee":       {"nom": "Vallée du Bandama", "chef_lieu": "Bouaké", "lat": 7.690, "lon": -5.030, "zone": "C", "sol": "M", "pluie_annuelle": "1 000 à 1 200 mm"},
    "lacs":         {"nom": "Lacs", "chef_lieu": "Dimbokro", "lat": 6.647, "lon": -4.705, "zone": "C", "sol": "M", "pluie_annuelle": "1 100 à 1 300 mm"},
    "montagnes":    {"nom": "Montagnes", "chef_lieu": "Man", "lat": 7.412, "lon": -7.554, "zone": "MO", "sol": "F", "pluie_annuelle": "1 600 à 2 200 mm"},
    "sassandra":    {"nom": "Sassandra-Marahoué", "chef_lieu": "Daloa", "lat": 6.877, "lon": -6.450, "zone": "C", "sol": "M", "pluie_annuelle": "1 200 à 1 500 mm"},
    "goh":          {"nom": "Gôh-Djiboua", "chef_lieu": "Gagnoa", "lat": 6.131, "lon": -5.951, "zone": "S", "sol": "F", "pluie_annuelle": "1 300 à 1 600 mm"},
    "bassassandra": {"nom": "Bas-Sassandra", "chef_lieu": "San-Pédro", "lat": 4.748, "lon": -6.636, "zone": "S", "sol": "F", "pluie_annuelle": "1 500 à 2 000 mm"},
    "comoe":        {"nom": "Comoé", "chef_lieu": "Abengourou", "lat": 6.730, "lon": -3.496, "zone": "S", "sol": "F", "pluie_annuelle": "1 300 à 1 700 mm"},
    "lagunes":      {"nom": "Lagunes", "chef_lieu": "Dabou", "lat": 5.325, "lon": -4.377, "zone": "S", "sol": "F", "pluie_annuelle": "1 600 à 2 000 mm"},
}

ZONES = {'N': {'nom': 'Nord soudanais',
       'description': 'Une seule saison des pluies, de mai à octobre, puis une longue saison sèche marquée '
                      "par l'harmattan.",
       'mois': 'SSSppPPPPpSS',
       'periodes': ['Installation des pluies',
                    'Pleine saison des pluies',
                    'Fin des pluies',
                    'Saison sèche, harmattan'],
       'etat_periode': ['p', 'P', 'p', 'S'],
       'cultures': [['Igname (plantation)',
                     'Coton (semis)',
                     'Maïs',
                     'Sorgho et mil',
                     'Arachide',
                     "Récolte de l'anacarde"],
                    ['Riz de bas-fond', 'Niébé', 'Entretien du coton et du maïs'],
                    ["Récolte du maïs, du sorgho et de l'arachide",
                     "Récolte de l'igname",
                     'Début de la récolte du coton'],
                    ['Maraîchage irrigué : oignon, tomate, chou',
                     'Riz irrigué',
                     'Fin de la récolte du coton',
                     "Floraison de l'anacarde"]],
       'calendrier': [{'culture': 'Igname',
                       'phases': [{'debut': 3, 'fin': 4, 'type': 'semis'},
                                  {'debut': 9, 'fin': 12, 'type': 'recolte'}]},
                      {'culture': 'Coton',
                       'phases': [{'debut': 6, 'fin': 7, 'type': 'semis'},
                                  {'debut': 10, 'fin': 12, 'type': 'recolte'}]},
                      {'culture': 'Maïs',
                       'phases': [{'debut': 5, 'fin': 6, 'type': 'semis'},
                                  {'debut': 8, 'fin': 9, 'type': 'recolte'}]},
                      {'culture': 'Sorgho et mil',
                       'phases': [{'debut': 6, 'fin': 7, 'type': 'semis'},
                                  {'debut': 10, 'fin': 11, 'type': 'recolte'}]},
                      {'culture': 'Arachide',
                       'phases': [{'debut': 5, 'fin': 6, 'type': 'semis'},
                                  {'debut': 8, 'fin': 9, 'type': 'recolte'}]},
                      {'culture': 'Riz de bas-fond',
                       'phases': [{'debut': 6, 'fin': 7, 'type': 'semis'},
                                  {'debut': 10, 'fin': 11, 'type': 'recolte'}]},
                      {'culture': 'Anacarde', 'phases': [{'debut': 2, 'fin': 5, 'type': 'recolte'}]},
                      {'culture': 'Oignon, tomate',
                       'phases': [{'debut': 11, 'fin': 12, 'type': 'semis'},
                                  {'debut': 2, 'fin': 3, 'type': 'recolte'}]}],
       'pluie_normale_mm': [3, 10, 30, 60, 110, 140, 190, 280, 210, 110, 20, 5]},
 'C': {'nom': 'Centre baouléen',
       'description': 'Deux saisons des pluies peu marquées, séparées par une courte saison sèche en juillet '
                      'et août.',
       'mois': 'SSpPPPssppSS',
       'periodes': ['Grande saison des pluies',
                    'Petite saison sèche',
                    'Petite saison des pluies',
                    'Grande saison sèche'],
       'etat_periode': ['P', 's', 'p', 'S'],
       'cultures': [['Maïs, premier cycle',
                     'Arachide',
                     'Riz pluvial',
                     'Igname (fin de plantation)',
                     "Récolte de l'anacarde"],
                    ["Récolte du maïs et de l'arachide", 'Préparation du second cycle'],
                    ['Maïs, second cycle', 'Niébé', "Récolte de l'igname précoce"],
                    ["Récolte de l'igname tardive",
                     'Maraîchage de contre-saison',
                     'Riz de bas-fond irrigué']],
       'calendrier': [{'culture': 'Igname',
                       'phases': [{'debut': 2, 'fin': 4, 'type': 'semis'},
                                  {'debut': 8, 'fin': 11, 'type': 'recolte'}]},
                      {'culture': 'Maïs, 1er cycle',
                       'phases': [{'debut': 3, 'fin': 4, 'type': 'semis'},
                                  {'debut': 7, 'fin': 7, 'type': 'recolte'}]},
                      {'culture': 'Maïs, 2e cycle',
                       'phases': [{'debut': 9, 'fin': 9, 'type': 'semis'},
                                  {'debut': 12, 'fin': 12, 'type': 'recolte'}]},
                      {'culture': 'Arachide',
                       'phases': [{'debut': 4, 'fin': 5, 'type': 'semis'},
                                  {'debut': 7, 'fin': 8, 'type': 'recolte'}]},
                      {'culture': 'Riz pluvial',
                       'phases': [{'debut': 5, 'fin': 6, 'type': 'semis'},
                                  {'debut': 9, 'fin': 10, 'type': 'recolte'}]},
                      {'culture': 'Anacarde', 'phases': [{'debut': 2, 'fin': 5, 'type': 'recolte'}]},
                      {'culture': 'Maraîchage',
                       'phases': [{'debut': 11, 'fin': 11, 'type': 'semis'},
                                  {'debut': 1, 'fin': 3, 'type': 'recolte'}]}],
       'pluie_normale_mm': [10, 40, 90, 130, 140, 140, 90, 100, 180, 110, 30, 15]},
 'S': {'nom': 'Sud forestier',
       'description': "Climat humide à deux saisons des pluies, la grande d'avril à juillet et la petite "
                      "d'octobre à novembre.",
       'mois': 'SSpPPPPssppS',
       'periodes': ['Grande saison des pluies',
                    'Petite saison sèche',
                    'Petite saison des pluies',
                    'Grande saison sèche'],
       'etat_periode': ['P', 's', 'p', 'S'],
       'cultures': [['Maïs',
                     'Riz pluvial et de bas-fond',
                     'Manioc',
                     'Banane plantain',
                     'Petite traite du cacao'],
                    ['Récolte du maïs', 'Petite traite du cacao', 'Entretien des plantations'],
                    ['Maïs, second cycle',
                     'Manioc',
                     'Maraîchage : tomate, gombo, aubergine',
                     'Traite principale du cacao'],
                    ['Traite principale du cacao',
                     'Récolte du café',
                     'Maraîchage irrigué',
                     'Riz de bas-fond irrigué']],
       'calendrier': [{'culture': 'Cacao',
                       'phases': [{'debut': 1, 'fin': 3, 'type': 'recolte'},
                                  {'debut': 5, 'fin': 8, 'type': 'recolte'},
                                  {'debut': 10, 'fin': 12, 'type': 'recolte'}]},
                      {'culture': 'Café',
                       'phases': [{'debut': 1, 'fin': 2, 'type': 'recolte'},
                                  {'debut': 11, 'fin': 12, 'type': 'recolte'}]},
                      {'culture': 'Maïs',
                       'phases': [{'debut': 3, 'fin': 4, 'type': 'semis'},
                                  {'debut': 7, 'fin': 7, 'type': 'recolte'},
                                  {'debut': 9, 'fin': 10, 'type': 'semis'},
                                  {'debut': 12, 'fin': 12, 'type': 'recolte'}]},
                      {'culture': 'Manioc',
                       'phases': [{'debut': 4, 'fin': 5, 'type': 'semis'},
                                  {'debut': 9, 'fin': 10, 'type': 'semis'}]},
                      {'culture': 'Banane plantain', 'phases': [{'debut': 4, 'fin': 6, 'type': 'semis'}]},
                      {'culture': 'Riz de bas-fond',
                       'phases': [{'debut': 4, 'fin': 5, 'type': 'semis'},
                                  {'debut': 8, 'fin': 8, 'type': 'recolte'}]},
                      {'culture': 'Maraîchage',
                       'phases': [{'debut': 1, 'fin': 2, 'type': 'recolte'},
                                  {'debut': 10, 'fin': 11, 'type': 'semis'},
                                  {'debut': 12, 'fin': 12, 'type': 'recolte'}]}],
       'pluie_normale_mm': [30, 50, 100, 170, 320, 500, 180, 40, 70, 170, 140, 80]},
 'MO': {'nom': 'Ouest montagneux',
        'description': 'Une longue saison des pluies de mars à octobre, la plus arrosée du pays, puis une '
                       'saison sèche courte.',
        'mois': 'SSpPPPPPPpSS',
        'periodes': ['Saison des pluies', 'Cœur de la saison des pluies', 'Fin des pluies', 'Saison sèche'],
        'etat_periode': ['P', 'P', 'p', 'S'],
        'cultures': [['Riz pluvial', 'Maïs', 'Manioc', 'Banane plantain'],
                     ['Entretien du riz et du maïs', 'Récolte du maïs', 'Petite traite du cacao'],
                     ['Récolte du riz pluvial', 'Traite principale du cacao', 'Début de la récolte du café'],
                     ['Récolte du café et du cacao', 'Riz de bas-fond irrigué', 'Maraîchage']],
        'calendrier': [{'culture': 'Riz pluvial',
                        'phases': [{'debut': 4, 'fin': 5, 'type': 'semis'},
                                   {'debut': 8, 'fin': 9, 'type': 'recolte'}]},
                       {'culture': 'Maïs',
                        'phases': [{'debut': 3, 'fin': 4, 'type': 'semis'},
                                   {'debut': 7, 'fin': 7, 'type': 'recolte'}]},
                       {'culture': 'Café',
                        'phases': [{'debut': 1, 'fin': 1, 'type': 'recolte'},
                                   {'debut': 11, 'fin': 12, 'type': 'recolte'}]},
                       {'culture': 'Cacao',
                        'phases': [{'debut': 1, 'fin': 2, 'type': 'recolte'},
                                   {'debut': 5, 'fin': 7, 'type': 'recolte'},
                                   {'debut': 10, 'fin': 12, 'type': 'recolte'}]},
                       {'culture': 'Manioc', 'phases': [{'debut': 4, 'fin': 6, 'type': 'semis'}]},
                       {'culture': 'Banane plantain', 'phases': [{'debut': 4, 'fin': 6, 'type': 'semis'}]},
                       {'culture': 'Riz de bas-fond',
                        'phases': [{'debut': 7, 'fin': 8, 'type': 'semis'},
                                   {'debut': 11, 'fin': 12, 'type': 'recolte'}]}],
        'pluie_normale_mm': [15, 60, 120, 150, 170, 200, 250, 280, 280, 170, 60, 20]}}


def periode_du_mois(mois: int) -> int:
    """Renvoie l'indice de période (0 à 3) d'un mois donné."""
    for p in PERIODES:
        if mois in p["mois"]:
            return p["code"]
    raise ValueError(f"Mois invalide : {mois}")


def periode_courante(jour: date | None = None) -> int:
    return periode_du_mois((jour or date.today()).month)


def cultures_possibles(region_key: str, periode: int) -> list[str]:
    region = REGIONS[region_key]
    return ZONES[region["zone"]]["cultures"][periode]


def verdict_semis(sol: str, humidite_sol: float | None, pluie_7j_prevue: float,
                  temperature_max: float) -> dict:
    """
    Indique si l'on peut semer une culture pluviale aujourd'hui.

    Renvoie un code (favorable, arrosage, deconseille), un libellé et une
    explication courte. Les seuils d'humidité dépendent du type de sol.
    """
    seuils = SOLS[sol]
    h = humidite_sol if humidite_sol is not None else 0.0
    if temperature_max >= 38:
        return {
            "code": "deconseille",
            "libelle": "Déconseillé, chaleur excessive",
            "explication": f"Températures supérieures à 38 °C : les jeunes plants souffriraient. Attendez une baisse de la chaleur.",
        }
    if h >= seuils["seuil_favorable"] and pluie_7j_prevue >= 15:
        return {
            "code": "favorable",
            "libelle": "Favorable pour semer",
            "explication": f"Sol humide ({h:.0f} %) et {pluie_7j_prevue:.0f} mm de pluie attendus sur 7 jours : vous pouvez semer les cultures pluviales.",
        }
    if h >= seuils["seuil_arrosage"] or pluie_7j_prevue >= 10:
        return {
            "code": "arrosage",
            "libelle": "Possible avec arrosage",
            "explication": f"Sol encore frais ({h:.0f} %) mais peu de pluie annoncée ({pluie_7j_prevue:.0f} mm sur 7 jours) : semez seulement si vous pouvez arroser.",
        }
    return {
        "code": "deconseille",
        "libelle": "Déconseillé sans irrigation",
        "explication": f"Sol sec ({h:.0f} %) et pas de pluie suffisante annoncée : réservez les semis aux bas-fonds et aux parcelles irriguées.",
    }
