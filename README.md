# Projet de Bases de Données Avancées 2025

Bienvenue dans notre projet !

---

## Initialisation

Pour initialiser notre base de données et la remplir :

```bash
cd creation
```
Puis dans `psql` :

```sql
\i init_bdd.sql
```

Si vous préférez faire manuellement :

```bash
cd creation
```
Puis dans `psql` :

```sql
\i create_table.sql      -- crée et initialise toutes les tables
\i create_triggers.sql   -- crée tous les triggers de notre BDD
\i insert_data.sql       -- peuple nos tables
```

---

## Les requêtes et tests

Vous trouverez dans le répertoire `etudes` différents fichiers.

### `test_triggers.sql`

Permet de tester et valider automatiquement le comportement de nos triggers. Il :

- Désactive temporairement des triggers pour le chargement initial (genre temps).
- Vide et remet à zéro les tables concernées (`TEMPS`, `Evenement`, `Utilisateur`, `Reservation`, `Billet`, etc.).
- Insère des données de test (événements, utilisateurs, réservations, billets).
- Réactive les triggers de contrôle du temps.
- Effectue, dans des transactions `BEGIN … ROLLBACK`, 7 scénarios de test :
    1. confirmation avant date de réservation,
    2. dépassement de capacité,
    3. modification du prix d'un billet confirmé,
    4. doublon de nom / prénom pour un même événement,
    5. insertion après le début de l'événement,
    6. modification pendant l'événement,
    7. annulation à moins de 24 h.
- Chaque tentative lève l'exception attendue et annule proprement la transaction.

---

### `prepares.sql`

Sert à remettre la base à zéro, la peupler avec un jeu de données cohérent, puis à illustrer l'usage de requêtes préparées :

- **Nettoyage & initialisation**
    - Vide toutes les tables (`TRUNCATE … RESTART IDENTITY CASCADE`) et initialise le temps simulé
- **Insertion des données de référence**
    - Phases de vente, statuts, événements, créneaux de connexion, utilisateurs et leurs périodes de validité de statuts.
- **Création de réservations & billets**
    - Désactivation temporaire de certains triggers bloquants pour le chargement, insertion des réservations puis des billets , puis réactivation des triggers.
- **Démonstration de requêtes préparées**
    - Prépare et exécute plusieurs requêtes pour :
        - lister les billets d'un utilisateur,
        - compter les billets confirmés par événement,
        - calculer la dépense totale d'un utilisateur,
        - rechercher des événements par mot-clé,
        - agrégats de ventes par catégorie,
        - lister les événements à venir,
        - afficher le top 5 des utilisateurs fidèles,
        - insérer un nouvel utilisateur,
        - mettre à jour la capacité d'un événement,
        - dresser un bilan des réservations confirmées vs non confirmées.

---

### `demo_requetes.sql`

Assurez-vous d'avoir votre BDD initialisée et remplie (cf. première partie). Pour charger et exécuter ces requêtes de démonstration :

```sql
\i demo_requetes.sql
```

- **Nombre de billets confirmés par événement**  
  Affiche, pour chaque événement, le nombre de billets au statut "Confirmé".

- **10 prochaines phases d'un événement non encore commencé**  
  Liste les 10 premiers créneaux à venir (phase + date & heure) après `current_instant()`.

- **Top utilisateurs par points fidélité**  
  Montre les 10 comptes avec le + de points_rewards (> 0).

- **Réservations confirmées et leurs billets**  
  Pour chaque réservation validée, affiche l'ID de la résa, le client et les billets associés.

- **Nombre de billets annulés par événement**  
  Compte, pour chaque événement, les billets dont le statut est annulé.

- **Sous-événements liés à un événement parent**  
  Montre pour chaque sous-événement l'ID et le nom de son évén parent.

---

### Fonctions SQL

Rendez-vous dans le sous-dossier `fonctions`. Assurez-vous d'avoir votre BDD initialisée et remplie (cf. première partie)

- **getCreneauxOccupationEvenement.sql**  
  ```sql
  \i getCreneauxOccupationEvenement.sql
  ```
  Cette fonction renvoie, pour un événement donné, la liste de ses créneaux (ID, début / fin, phase) et le nombre d'utilisateurs qui y sont affectés.

- **getFileAttenteEvenement.sql**  
  ```sql
  \i getFileAttenteEvenement.sql
  ```
  Elle liste la file d'attente d'un événement donné, avec l'ordre (numero_place), l'utilisateur (ID, nom, prénom) et l'instant d'inscription.

- **getHistoriqueBilletsUtilisateur.sql**  
  ```sql
  \i getHistoriqueBilletsUtilisateur.sql
  ```
  Retourne l'historique des billets d'un utilisateur (ID du billet, événement, statut, siège, prix), trié par ID de billet.

- **getPlacesRestantesEvenement.sql**  
  ```sql
  \i getPlacesRestantesEvenement.sql
  ```
  Calcule, pour un événement, sa capacité maximale, le nombre de billets confirmés et le nombre de places restantes.

- **getStatsEvenement.sql**  
  ```sql
  \i getStatsEvenement.sql
  ```
  Fournit un récap global d'un événement : total de billets (confirmés / annulés), file d'attente, taux de remplissage et prix moyen des billets confirmés.

- **getUtilisateursAvecStatutActif.sql**  
  Pour l'importer et créer la fonction :
  ```sql
  \i getUtilisateursAvecStatutActif.sql
  ```
  Liste les utilisateurs dont un statut (Standard, Silver, Gold, etc.) est actif à l'instant simulé (date & heure passés en paramètres).

---

## Auteurs

- Evan JOFFRIN (22102052)
- Ali ELJAMAI (22104439)
