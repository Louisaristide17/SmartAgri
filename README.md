# SmartAgri

[![CI](https://github.com/Louisaristide17/SmartAgri/actions/workflows/ci.yml/badge.svg)](https://github.com/Louisaristide17/SmartAgri/actions/workflows/ci.yml)

SmartAgri aide les exploitants de Côte d'Ivoire à suivre leurs parcelles et à décider quand semer, quoi cultiver et comment entretenir leurs cultures. L'application croise le calendrier cultural de chaque district, la météo réelle du jour et les caractéristiques du sol, et propose un conseiller agricole qui répond aux questions en tenant compte de ce contexte.

Une même API sert trois interfaces :

- **Web** : HTML, CSS et JavaScript sans étape de compilation, installable comme application (PWA).
- **Mobile et desktop** : application Flutter pour Android, iOS, Windows, macOS et Linux.
- **API** : FastAPI, PostgreSQL et PostGIS, migrations Alembic, conseiller relié à Groq.

**Démo en ligne : https://louisaristide17.github.io/SmartAgri/** (compte `demo@smartagri.com`, mot de passe `Demo1234!`).

![Tableau de bord](docs/captures/web-tableau-de-bord.png)

## Sommaire

- [Fonctionnalités](#fonctionnalités)
- [Architecture](#architecture)
- [Démarrage rapide avec Docker](#démarrage-rapide-avec-docker)
- [Déploiement](#déploiement)
- [Développement local](#développement-local)
- [Base de données](#base-de-données)
- [Tests et intégration continue](#tests-et-intégration-continue)
- [Sécurité](#sécurité)
- [API](#api)
- [Organisation du dépôt](#organisation-du-dépôt)
- [Sources des données](#sources-des-données)

## Fonctionnalités

| Rubrique | Contenu |
|---|---|
| Tableau de bord | Surface suivie, travaux du moment tirés du calendrier cultural, avis de semis du jour pour chaque région où se trouvent les parcelles. |
| Parcelles | Ajout, modification, suppression, estimation du rendement, recherche des parcelles autour d'un point. Carte agricole à droite. |
| Calendrier cultural | Périodes de semis et de récolte de la région choisie sur la carte, et travaux à prévoir sur les parcelles. |
| Météo | Météo du chef-lieu de la région, prévisions sur 7 jours, pluies moyennes, cultures de la saison. |
| Conseiller | Questions libres sur les cultures, les sols et le calendrier. Les réponses tiennent compte de la région, de la période et de la météo du jour. Les questions hors du domaine agricole sont refusées. |

**Carte agricole.** Les 12 districts du pays, avec trois affichages : saisons pour l'une des quatre périodes de l'année, types de sols, avis de semis du jour. Un clic sur une région affiche son chef-lieu, sa zone climatique, son sol dominant, sa météo et les cultures possibles sur la période.

**Avis de semis.** Calculé pour chaque région à partir de l'humidité du sol, de la pluie annoncée sur 7 jours et de la température maximale, avec des seuils propres à chaque type de sol. Trois résultats : favorable, possible avec arrosage, déconseillé sans irrigation.

<table>
  <tr>
    <td width="50%"><img src="docs/captures/web-calendrier-cultural.png" alt="Calendrier cultural"></td>
    <td width="50%"><img src="docs/captures/conseiller-refus.png" alt="Conseiller agricole"></td>
  </tr>
  <tr>
    <td align="center">Calendrier cultural par district</td>
    <td align="center">Conseiller : une demande hors sujet est refusée</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/captures/desktop-parcelles.png" alt="Application desktop, parcelles"></td>
    <td width="50%"><img src="docs/captures/desktop-calendrier.png" alt="Application desktop, calendrier"></td>
  </tr>
  <tr>
    <td align="center">Application desktop (Flutter) : parcelles</td>
    <td align="center">Application desktop (Flutter) : calendrier</td>
  </tr>
</table>

<p align="center">
  <img src="docs/captures/mobile-accueil.png" alt="Application mobile, accueil" width="260">
  &nbsp;&nbsp;
  <img src="docs/captures/mobile-meteo.png" alt="Application mobile, météo" width="260">
</p>

## Architecture

```mermaid
flowchart LR
    subgraph Clients
        WEB["Interface web<br/>HTML, CSS, JS, PWA"]
        APP["Application Flutter<br/>Android, iOS, Windows,<br/>macOS, Linux"]
    end

    subgraph Serveur["API FastAPI"]
        SEC["Middleware de sécurité<br/>CORS, en-têtes, limites de débit"]
        R["Routeurs<br/>auth, parcelles, carte,<br/>météo, estimation, conseiller"]
        AGRO["Référentiel agronomique<br/>12 districts, sols, saisons"]
        SEC --> R
        R --> AGRO
    end

    DB[("PostgreSQL 16<br/>PostGIS 3.4")]
    OM["Open-Meteo<br/>météo et prévisions"]
    GROQ["Groq<br/>modèle de langage"]

    WEB -- "HTTPS, JSON, jeton JWT" --> SEC
    APP -- "HTTPS, JSON, jeton JWT" --> SEC
    R -- "SQLAlchemy 2, Alembic" --> DB
    R --> OM
    R --> GROQ
```

| Choix | Raison |
|---|---|
| FastAPI et Pydantic | Validation stricte des entrées (champs inconnus refusés, bornes, formats), documentation OpenAPI générée. |
| PostgreSQL et PostGIS | Les parcelles sont des objets géographiques : distances géodésiques, index spatial GiST, export GeoJSON. |
| Colonne `geom` générée par la base | La géométrie est calculée par PostgreSQL à partir de la latitude et de la longitude : elle ne peut pas diverger des coordonnées, et l'application n'a aucun code de synchronisation à maintenir. |
| Alembic | Évolutions du schéma versionnées, réversibles et vérifiées en intégration continue (`alembic check`). |
| SQLite en secours | Un poste sans Docker démarre l'application en un clic (`start.bat`). Les calculs de distance sont alors faits en Python, avec la même interface. |
| Interface web sans framework | Aucune étape de compilation, pages légères adaptées aux connexions mobiles lentes, installables hors ligne. |
| Flutter | Un seul code pour cinq plateformes, avec la même charte que l'interface web. |

## Démarrage rapide avec Docker

Prérequis : Docker Desktop (ou Docker Engine avec le plugin Compose).

```bash
git clone https://github.com/Louisaristide17/SmartAgri.git
cd SmartAgri
cp .env.example .env          # facultatif : clé Groq, clé de signature
docker compose up --build
```

| Service | Adresse |
|---|---|
| Interface web | http://localhost:5500 |
| API | http://localhost:8000 |
| Documentation de l'API | http://localhost:8000/docs |
| PostgreSQL | `localhost:5432`, base et utilisateur `smartagri` |

Au premier démarrage, l'API applique les migrations et crée un compte de démonstration avec quatre parcelles géolocalisées :

| Adresse e-mail | Mot de passe |
|---|---|
| demo@smartagri.com | Demo1234! |

Sans clé Groq, le conseiller répond à partir de sa base de connaissances locale et de la fiche de la région.

## Déploiement

La démo en ligne repose sur trois offres gratuites :

| Élément | Hébergeur | Configuration |
|---|---|---|
| Interface web | GitHub Pages | [.github/workflows/pages.yml](.github/workflows/pages.yml), publiée à chaque modification de `frontend/` |
| API | Vercel, fonctions Python (dossier racine du projet : `backend/`) | [backend/vercel.json](backend/vercel.json) |
| Base de données | Neon, PostgreSQL avec PostGIS | adresse fournie à Vercel dans `DATABASE_URL` |

Les migrations sont appliquées par l'API à son démarrage, y compris l'activation de PostGIS. Variables à définir sur Vercel : `DATABASE_URL`, `SECRET_KEY`, `GROQ_API_KEY`, `ALLOWED_ORIGINS=https://louisaristide17.github.io`, `ENV=production`. L'image Docker de `backend/` permet aussi un déploiement sur tout hébergeur de conteneurs. En production (`ENV=production`), la documentation interactive est masquée et seule l'interface publiée sur GitHub Pages peut appeler l'API.

## Développement local

### Windows, en un clic

Double-cliquez sur `start.bat`. Le script installe les dépendances, démarre l'API sur une base SQLite locale et l'interface web, puis ouvre le navigateur sur la page de connexion.

### Pas à pas

```bash
cd backend
python -m venv venv
venv\Scripts\activate             # Windows
# source venv/bin/activate        # Linux ou macOS
pip install -r requirements-dev.txt
copy .env.example .env            # cp sous Linux ou macOS
uvicorn main:app --reload --port 8000
```

Dans un second terminal :

```bash
cd frontend
python -m http.server 5500
```

Pour travailler sur PostgreSQL sans lancer toute la pile, démarrez seulement la base avec `docker compose up db` et indiquez dans `backend/.env` :

```
DATABASE_URL=postgresql://smartagri:smartagri@localhost:5432/smartagri
```

L'application Flutter est décrite dans [mobile/README.md](mobile/README.md).

### Configuration (`backend/.env`)

| Variable | Rôle |
|---|---|
| `DATABASE_URL` | `postgresql://...` ou `sqlite:///./smartagri.db` (valeur par défaut). |
| `SECRET_KEY` | Clé de signature des jetons. Laissée vide, une clé aléatoire est générée dans `backend/.secret_key`. |
| `ACCESS_TOKEN_EXPIRE_MINUTES` | Durée d'une session, 480 minutes par défaut, 1440 au maximum. |
| `GROQ_API_KEY`, `GROQ_MODEL` | Clé et modèle du conseiller agricole. |
| `ALLOWED_ORIGINS` | Interfaces autorisées à appeler l'API, séparées par des virgules. |
| `ENV` | `dev` ou `production` (documentation masquée, origines locales refusées). |
| `DEMO_ACCOUNT` | `true` pour créer le compte de démonstration au démarrage. |

## Base de données

```mermaid
erDiagram
    users ||--o{ parcelles : possede
    users ||--o{ predictions : demande
    users ||--o{ conversations : echange
    parcelles ||--o{ predictions : concerne

    users {
        int id PK
        string email UK
        string hashed_pwd
        string role
    }
    parcelles {
        int id PK
        int user_id FK
        string nom
        float superficie
        string type_sol
        string culture
        float latitude
        float longitude
        string region
        geometry geom "Point 4326, généré, index GiST"
    }
    predictions {
        int id PK
        int user_id FK
        int parcelle_id FK
        float rendement_predit
    }
    conversations {
        int id PK
        int user_id FK
        string role
        text content
    }
```

Les migrations se trouvent dans `backend/migrations/versions/` et sont appliquées automatiquement au démarrage de l'API. Elles se manipulent aussi à la main depuis `backend/` :

```bash
alembic upgrade head                          # appliquer
alembic downgrade -1                          # revenir d'une version
alembic revision --autogenerate -m "message"  # après une modification de models.py
alembic check                                 # vérifier que modèles et migrations concordent
```

Une base SQLite créée par une version antérieure de l'application est reconnue au démarrage, rattachée à la première migration puis mise à jour, sans perte de données.

Exemple de requête spatiale exécutée par `GET /api/parcelles/proximite` :

```sql
SELECT id, ST_Distance(geom::geography, ST_MakePoint(:lon, :lat)::geography) / 1000 AS km
FROM parcelles
WHERE user_id = :uid
  AND ST_DWithin(geom::geography, ST_MakePoint(:lon, :lat)::geography, :rayon_m)
ORDER BY km;
```

## Tests et intégration continue

```bash
cd backend
pytest                          # fonctions géographiques et migrations
python tests/test_securite.py   # 59 contrôles d'attaque sur l'API
```

À chaque envoi et à chaque pull request, GitHub Actions ([.github/workflows/ci.yml](.github/workflows/ci.yml)) :

1. applique, annule puis réapplique les migrations sur PostgreSQL et PostGIS, et vérifie qu'elles concordent avec les modèles ;
2. exécute les tests sur PostgreSQL, puis sur SQLite ;
3. construit les images Docker, démarre la pile complète et interroge l'API et l'interface.

## Sécurité

Le détail des protections et des contrôles figure dans [SECURITE.md](SECURITE.md). En résumé : mots de passe hachés avec bcrypt, jetons JWT signés et à durée bornée, validation stricte des entrées, isolement des données entre comptes, limitation du débit (connexion, inscription, conseiller), en-têtes de sécurité, CORS limité aux interfaces connues, conseiller cantonné au domaine agricole. Aucun secret n'est versionné : `.env`, `.secret_key` et les bases locales sont exclus par `.gitignore`.

## API

Documentation interactive : http://localhost:8000/docs (désactivée quand `ENV=production`).

| Méthode | Route | Rôle |
|---|---|---|
| POST | `/api/auth/register` | Créer un compte |
| POST | `/api/auth/login` | Se connecter, renvoie un jeton |
| GET, PUT | `/api/auth/me` | Consulter ou modifier son profil |
| GET, POST | `/api/parcelles/` | Lister ou créer ses parcelles |
| GET, PUT, DELETE | `/api/parcelles/{id}` | Consulter, modifier ou supprimer une parcelle |
| GET | `/api/parcelles/proximite?lat=&lon=&rayon_km=` | Parcelles autour d'un point, triées par distance |
| GET | `/api/parcelles/geojson` | Parcelles au format GeoJSON |
| POST | `/api/prediction/` | Estimer le rendement d'une parcelle |
| GET | `/api/prediction/historique` | Estimations passées |
| GET | `/api/carte/regions?periode=` | Les 12 districts : zone, sol, saison et cultures pour une période |
| GET | `/api/carte/meteo` | Météo du jour et avis de semis des 12 districts |
| GET | `/api/carte/regions/{id}?periode=` | Fiche complète d'un district |
| GET | `/api/meteo/{ville}` | Météo actuelle d'une ville |
| GET | `/api/meteo/{ville}/previsions` | Prévisions sur 7 jours |
| POST | `/api/agribot/message` | Poser une question au conseiller |
| GET, DELETE | `/api/agribot/historique` | Lire ou effacer la conversation |

## Organisation du dépôt

```
.
├── docker-compose.yml          base PostGIS, API, interface web
├── start.bat                   démarrage local en un clic sous Windows (SQLite)
├── .github/workflows/ci.yml    intégration continue
├── backend/
│   ├── main.py                 application FastAPI
│   ├── database.py             connexion PostgreSQL ou SQLite
│   ├── db_setup.py             migrations au démarrage
│   ├── seed.py                 compte de démonstration
│   ├── models.py, schemas.py   tables et validation
│   ├── geo.py                  requêtes spatiales (PostGIS, repli Python)
│   ├── agro_regions.py         districts, zones climatiques, sols, saisons, avis de semis
│   ├── auth.py, security.py    jetons, mots de passe, protections transverses
│   ├── routers/                auth, parcelles, carte, météo, estimation, conseiller
│   ├── migrations/             migrations Alembic
│   ├── tests/                  tests géographiques et contrôles de sécurité
│   └── Dockerfile
├── frontend/
│   ├── login/                  connexion et création de compte
│   ├── app/pages/              tableau de bord, parcelles, calendrier, météo, conseiller
│   ├── app/assets/             styles, scripts, icônes
│   └── Dockerfile              service nginx
├── mobile/                     application Flutter
└── docs/captures/              captures d'écran
```

## Sources des données

- Contours des districts : Natural Earth, domaine public. Les anciennes régions sont regroupées dans les 12 districts de 2011.
- Météo : Open-Meteo, gratuit et sans clé.
- Calendriers culturaux, zones climatiques et sols : repères agronomiques généraux pour la Côte d'Ivoire, à titre indicatif. Les dates exactes dépendent de l'installation des pluies dans chaque localité.
