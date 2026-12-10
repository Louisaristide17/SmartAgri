# SmartAgri, application mobile et desktop

Application Flutter de SmartAgri. Un seul code pour Android, iOS, Windows, macOS, Linux et le navigateur. Elle reprend la charte et les écrans de l'interface web :

- **Accueil** : surface suivie, travaux du moment tirés du calendrier cultural, avis de semis du jour pour chaque région où vous avez une parcelle.
- **Parcelles** : liste, ajout, modification, suppression, estimation du rendement. La carte agricole est à droite sur grand écran, sous la liste sur téléphone.
- **Calendrier cultural** : semis et récoltes de la région choisie sur la carte, et travaux à prévoir sur vos parcelles de cette région.
- **Météo** : météo réelle du chef-lieu de la région (Open-Meteo), prévisions sur 7 jours, pluies moyennes et cultures de la saison.
- **Conseiller** : questions libres. Les réponses tiennent compte de la région, de la période et de la météo du jour.

La carte couvre les 12 districts de Côte d'Ivoire. Elle se colore selon trois affichages : saisons de la période choisie, types de sols, ou avis de semis du jour. Un appui sur une région affiche sa fiche.

## Prérequis

- Flutter 3.35 ou plus récent ([installation](https://docs.flutter.dev/get-started/install))
- Le serveur SmartAgri lancé (dossier `backend`, voir le README principal)
- Pour Android : Android Studio et un émulateur, ou un téléphone en mode développeur
- Pour iOS et macOS : un Mac avec Xcode
- Pour Windows : Visual Studio 2022 avec la charge de travail « Développement Desktop en C++ »

## Lancer l'application

```bash
cd smartagri/mobile
flutter pub get

# Émulateur Android : le serveur de l'ordinateur est joint à l'adresse 10.0.2.2
flutter run

# Téléphone sur le même réseau Wi-Fi que l'ordinateur qui fait tourner le serveur
flutter run --dart-define=API_BASE=http://192.168.1.20:8000

# Desktop
flutter run -d windows     # ou macos, linux
```

Remplacez `192.168.1.20` par l'adresse IP de l'ordinateur qui héberge le serveur. Sans `API_BASE`, l'application utilise `10.0.2.2:8000` sur l'émulateur Android et `localhost:8000` ailleurs.

Compte de démonstration : `demo@smartagri.com`, mot de passe `Demo1234!`. Le bouton « Essayer avec le compte de démonstration » de l'écran de connexion le remplit pour vous.

## Construire les versions à distribuer

```bash
flutter build apk --release --dart-define=API_BASE=https://api.votre-domaine.ci
flutter build appbundle --release --dart-define=API_BASE=https://api.votre-domaine.ci   # Google Play
flutter build windows --release --dart-define=API_BASE=https://api.votre-domaine.ci
flutter build macos --release --dart-define=API_BASE=https://api.votre-domaine.ci
flutter build linux --release --dart-define=API_BASE=https://api.votre-domaine.ci
flutter build web --release --dart-define=API_BASE=https://api.votre-domaine.ci
```

En production, servez l'API en HTTPS. L'autorisation du trafic HTTP non chiffré (`usesCleartextTraffic` sur Android, réseau local sur iOS) n'est là que pour les essais sur le réseau local.

## Organisation du code

```
lib/
  main.dart                    démarrage, langue française, reprise de la session
  theme.dart                   couleurs et styles de la charte SmartAgri
  services/api.dart            appels au serveur, session enregistrée sur l'appareil
  data/carte_data.dart         contours des 12 districts (Natural Earth, domaine public)
  data/referentiels.dart       cultures, sols, saisons, avis de semis, formats français
  widgets/carte_agricole.dart  carte interactive et fiche de la région
  widgets/calendrier_grid.dart grille du calendrier cultural
  widgets/common.dart          blocs d'interface communs
  screens/                     connexion, cadre de navigation et les cinq rubriques
assets/google_fonts/           polices Inter et Sora (licence OFL), embarquées pour fonctionner sans connexion
```

Sur un écran de plus de 900 pixels de large, la navigation passe dans une barre latérale, comme sur le web. En dessous, elle est en bas de l'écran.

## Vérifications

```bash
flutter analyze
flutter test
```
