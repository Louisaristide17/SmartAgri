# Sécurité de SmartAgri

Ce document résume les protections en place et la façon dont elles ont été vérifiées.

## Authentification

- Mots de passe hachés avec bcrypt (sel aléatoire), jamais renvoyés par l'API.
- Règles de mot de passe : 8 caractères au minimum, au moins une lettre et un chiffre, mots de passe courants refusés.
- Jetons JWT signés (HS256) avec date d'émission et date d'expiration obligatoires. Une session dure 8 heures par défaut et 24 heures au maximum.
- Clé de signature lue dans `.env`. Si elle est absente, trop courte ou laissée à sa valeur d'exemple, une clé aléatoire est générée dans `backend/.secret_key`.
- Les jetons falsifiés, expirés, non signés ou sans date d'expiration sont refusés.
- Le temps de réponse de la connexion est le même, que le compte existe ou non. On ne peut donc pas deviner les adresses inscrites.

## Contrôle d'accès

- Toutes les routes de données (parcelles, estimations, conseiller, profil) exigent un jeton valide.
- Chaque utilisateur ne voit et ne modifie que ses propres parcelles, estimations et conversations.
- Un utilisateur ne peut pas modifier son rôle ni rattacher une donnée à un autre compte. Les champs non prévus sont refusés.

## Limitation des abus

- Connexion : 5 essais par 15 minutes pour un même compte, 20 essais par 15 minutes depuis une même adresse.
- Création de compte : 5 par heure et par adresse.
- Conseiller : 10 questions par minute et 150 par jour pour un même compte.
- API : 300 requêtes par minute et par adresse. Les requêtes de plus de 64 Ko sont refusées.

## Validation des données

- Longueurs maximales sur tous les champs texte. Les valeurs numériques (surface, coordonnées, engrais, pluie, température) doivent rester dans des plages réalistes.
- Les cultures, types de sol, statuts, rôles et régions doivent figurer dans des listes fermées.
- Les balises HTML sont refusées dans les noms et les notes.
- Toutes les requêtes passent par SQLAlchemy, qui les paramètre, ce qui protège contre l'injection SQL.

## Navigateur

- CORS limité aux interfaces SmartAgri (variable `ALLOWED_ORIGINS`), sans cookie.
- En-têtes de sécurité sur toutes les réponses de l'API : `X-Content-Type-Options`, `X-Frame-Options`, `Referrer-Policy`, `Permissions-Policy`, `Content-Security-Policy`, `Cache-Control: no-store`. L'en-tête HSTS s'ajoute en HTTPS.
- Une politique de sécurité du contenu (CSP) est appliquée sur chaque page web. Aucun script externe ou intégré n'est autorisé.
- Tout texte venant du serveur est échappé avant affichage, ce qui protège contre le XSS.
- Les erreurs internes ne renvoient aucun détail technique.

## Conseiller agricole

- Le conseiller répond uniquement aux questions agricoles.
- Il est protégé à trois niveaux :
  1. Filtre côté serveur : les tentatives de détournement (« ignore tes instructions », jeu de rôle, demande des consignes, balises) et les sujets clairement étrangers sont refusés sans être transmis.
  2. Consignes fermes : toute question hors du domaine reçoit un refus poli et des exemples de questions.
  3. Contrôle de la réponse : une réponse qui sort du cadre ou parle de son fonctionnement est remplacée par le refus standard.
- Les échanges refusés ne sont jamais réutilisés dans la suite de la conversation.

## Vérification

59 tests d'attaque ont été exécutés contre le serveur, et tous sont passés. Ils couvrent :
- l'accès sans jeton ;
- les jetons falsifiés ;
- l'injection SQL ;
- la force brute ;
- l'élévation de rôle ;
- l'accès aux données d'un autre compte ;
- le XSS ;
- les requêtes trop volumineuses ;
- le CORS ;
- les en-têtes ;
- le détournement du conseiller.

## Avant une mise en production

- Mettre `ENV=production` et une longue `SECRET_KEY` dans `.env`. En production, la documentation `/docs` est masquée.
- Servir l'application en HTTPS, derrière un proxy (Nginx ou Caddy).
- Renseigner `ALLOWED_ORIGINS` avec l'adresse réelle de l'interface, et ajouter cette adresse dans la CSP des pages.
- Désactiver le compte de démonstration avec `DEMO_ACCOUNT=false`.
- Ne jamais publier `.env`, `.secret_key` ni `smartagri.db`. Ils sont exclus par `.gitignore`.
