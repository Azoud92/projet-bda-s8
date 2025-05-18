\echo '--- Nettoyage et ajout de données de test ---'

-- Nettoyage des tables existantes
TRUNCATE TABLE Billet, FileAttente, Reservation, UtilisateurCreneau, UtilisateurStatut, CreneauConnexion, Evenement, 
    Phase, Statut, Utilisateur, RegleResaEvenement, RegleResaStatut, RegleQuota, RegleTarif, RegleEchange,
    RegleAnnulation, RegleResa, TEMPS

RESTART IDENTITY CASCADE;


-- Initialisation de la table TEMPS
INSERT INTO TEMPS (jour, heure) VALUES (200, 10);

-- Insertion des phases
INSERT INTO Phase (nom_phase) VALUES ('Prévente'), ('Vente générale'), ('Dernière minute');

-- Insertion des statuts utilisateurs
INSERT INTO Statut (nom_statut, description_statut) VALUES 
    ('Standard', 'Statut de base sans avantage particulier'),
    ('Silver', 'Accès prioritaire 24h avant la vente générale'),
    ('Gold', 'Accès prioritaire 48h et réduction 5%'),
    ('Platinum', 'Accès prioritaire 72h et réduction 15%');

-- Ajout d'événements
INSERT INTO Evenement (id_even, nom_even, debut_even_jour, debut_even_heure, fin_even_jour, fin_even_heure, lieu, capacite_max)
VALUES 
  (11000, 'PSG vs Bayern Munich', 300, 21, 300, 23, 'Parc des Princes', 12),
  (11001, 'PSG vs Manchester City', 320, 20, 320, 22, 'Parc des Princes', 15),
  (11002, 'PSG vs Juventus', 340, 19, 340, 21, 'Parc des Princes', 8);

-- Ajout de créneaux de connexion pour ces événements
INSERT INTO CreneauConnexion (id_creneau, id_even, debut_creneau_jour, debut_creneau_heure, fin_creneau_jour, fin_creneau_heure, phase)
VALUES 
  (1000, 11000, 290, 10, 295, 23, 'Prévente'),
  (1001, 11000, 296, 10, 299, 23, 'Vente générale'),
  (1002, 11001, 310, 10, 315, 23, 'Prévente'),
  (1003, 11001, 316, 10, 319, 23, 'Vente générale'),
  (1004, 11002, 330, 10, 335, 23, 'Prévente'),
  (1005, 11002, 336, 10, 339, 23, 'Vente générale');

-- Ajoute d'utilisateurs
INSERT INTO Utilisateur (id_utilisateur, email, nom, prenom, hash_mot_de_passe, date_inscription_jour, date_inscription_heure, points_rewards)
VALUES 
  (12001, 'marie.legrand@gmail.com', 'Legrand', 'Marie', 'azerty123', 200, 8, 100),
  (12002, 'julien.robert@gmail.com', 'Robert', 'Julien', 'qwerty123', 200, 9, 50),
  (12003, 'thomas.durand@outlook.fr', 'Durand', 'Thomas', 'secret456', 210, 14, 250),
  (12004, 'nathalie.petit@yahoo.fr', 'Petit', 'Nathalie', 'psgfan2023', 220, 10, 500);

-- Attribution des statuts
INSERT INTO UtilisateurStatut (id_utilisateur, nom_statut, debut_acquisition_jour, debut_acquisition_heure, fin_acquisition_jour, fin_acquisition_heure)
VALUES
  (12001, 'Standard', 200, 0, 400, 23),
  (12002, 'Standard', 200, 0, 400, 23),
  (12003, 'Gold', 210, 0, 410, 23),
  (12004, 'Platinum', 220, 0, 420, 23);

-- Création de réservations
INSERT INTO Reservation (id_resa, id_utilisateur, date_resa_jour, date_resa_heure, mode_paiement, date_confirmation_jour, date_confirmation_heure)
VALUES 
  (13001, 12001, 250, 10, 'Carte Bancaire', 252, 14),
  (13002, 12002, 255, 11, 'Carte Bancaire', NULL, NULL),
  (13003, 12003, 260, 15, 'PayPal', 261, 9),
  (13004, 12004, 265, 12, 'Apple Pay', 265, 18),
  (13005, 12001, 270, 14, 'Google Pay', 271, 10),
  (13006, 12003, 272, 16, 'Carte Bancaire', 273, 11);

-- Désactivation de certains triggers qui pourraient interférer avec l'insertion de nos données de test
ALTER TABLE Billet DISABLE TRIGGER check_capacite_evenement;
ALTER TABLE Billet DISABLE TRIGGER check_conflit_horaire_billet;
ALTER TABLE Billet DISABLE TRIGGER check_quota_utilisateur;
ALTER TABLE Billet DISABLE TRIGGER check_billet_evenement_deja_commence;
ALTER TABLE Billet DISABLE TRIGGER auto_appliquer_reduction;

-- Création de billets 
INSERT INTO Billet (id_billet, id_resa, id_even, categorie_billet, numero_siege, prix_individuel, statut_billet, nom_billet, prenom_billet)
VALUES 
  (14001, 13001, 11000, 'Premium', 101, 180.00, 'Confirmé', 'Legrand', 'Marie'),
  (14002, 13001, 11000, 'Premium', 102, 180.00, 'Confirmé', 'Legrand', 'Paul'),
  (14003, 13002, 11000, 'Standard', 103, 90.00, 'Réservé', 'Robert', 'Julien'),
  (14004, 13002, 11000, 'Standard', 104, 90.00, 'Réservé', 'Robert', 'Sophie'),
  (14005, 13003, 11001, 'VIP', 101, 300.00, 'Confirmé', 'Durand', 'Thomas'),
  (14006, 13003, 11001, 'VIP', 102, 300.00, 'Confirmé', 'Durand', 'Elise'),
  (14007, 13004, 11001, 'Loge', 103, 400.00, 'Confirmé', 'Petit', 'Nathalie'),
  (14008, 13004, 11001, 'Loge', 104, 400.00, 'Confirmé', 'Petit', 'Marc'),
  (14009, 13005, 11002, 'Tribune', 101, 120.00, 'Confirmé', 'Legrand', 'Marie'),
  (14010, 13005, 11002, 'Tribune', 102, 120.00, 'Confirmé', 'Legrand', 'Paul'),
  (14011, 13006, 11002, 'Premium', 103, 200.00, 'Confirmé', 'Durand', 'Thomas'),
  (14012, 13006, 11002, 'Premium', 104, 200.00, 'Confirmé', 'Durand', 'Elise');

-- Réactivation des triggers
ALTER TABLE Billet ENABLE TRIGGER check_capacite_evenement;
ALTER TABLE Billet ENABLE TRIGGER check_conflit_horaire_billet;
ALTER TABLE Billet ENABLE TRIGGER check_quota_utilisateur;
ALTER TABLE Billet ENABLE TRIGGER check_billet_evenement_deja_commence;
ALTER TABLE Billet ENABLE TRIGGER auto_appliquer_reduction;


-- Début du test des PREPARE
\echo '--- Billets d\'un utilisateur donné ---'
PREPARE billets_utilisateur (INT) AS
  SELECT b.id_billet, e.nom_even, b.statut_billet, b.categorie_billet, b.numero_siege, b.prix_individuel
  FROM Billet b
  JOIN Reservation r ON b.id_resa = r.id_resa
  JOIN Evenement e ON b.id_even = e.id_even
  WHERE r.id_utilisateur = $1
  ORDER BY e.debut_even_jour, e.debut_even_heure;

\echo '--- EXECUTE pour Marie Legrand ---'
EXECUTE billets_utilisateur(12001);

\echo '--- EXECUTE pour Thomas Durand ---'
EXECUTE billets_utilisateur(12003);

DEALLOCATE billets_utilisateur;


\echo '--- Nombre de billets confirmés pour un événement ---'
PREPARE nb_billets_confirmes (INT) AS
  SELECT e.nom_even, COUNT(*) AS nb_confirmes
  FROM Billet b
  JOIN Evenement e ON b.id_even = e.id_even
  WHERE b.statut_billet = 'Confirmé' AND b.id_even = $1
  GROUP BY e.nom_even;

\echo '--- EXECUTE pour PSG vs Bayern Munich ---'
EXECUTE nb_billets_confirmes(11000);

\echo '--- EXECUTE pour PSG vs Manchester City ---'
EXECUTE nb_billets_confirmes(11001);

DEALLOCATE nb_billets_confirmes;


\echo '--- Total dépensé par un utilisateur ---'
PREPARE depense_utilisateur (INT) AS
  SELECT u.id_utilisateur, u.nom, u.prenom, SUM(b.prix_individuel) AS total_depense,
         COUNT(DISTINCT b.id_even) AS nb_evenements
  FROM Billet b
  JOIN Reservation r ON b.id_resa = r.id_resa
  JOIN Utilisateur u ON r.id_utilisateur = u.id_utilisateur
  WHERE r.id_utilisateur = $1 AND b.statut_billet = 'Confirmé'
  GROUP BY u.id_utilisateur, u.nom, u.prenom;

\echo '--- EXECUTE pour Marie Legrand ---'
EXECUTE depense_utilisateur(12001);

\echo '--- EXECUTE pour Thomas Durand ---'
EXECUTE depense_utilisateur(12003);

DEALLOCATE depense_utilisateur;


\echo '--- Recherche d''événements par mot-clé dans le nom ---'
PREPARE recherche_evenements (TEXT) AS
  SELECT id_even, nom_even, debut_even_jour, debut_even_heure, lieu, 
         capacite_max - (
           SELECT COUNT(*) FROM Billet 
           WHERE id_even = e.id_even AND statut_billet != 'Annulé'
         ) AS places_restantes
  FROM Evenement e
  WHERE lower(nom_even) LIKE lower($1)
  ORDER BY debut_even_jour, debut_even_heure;

\echo '--- EXECUTE : Recherche PSG ---'
EXECUTE recherche_evenements('%PSG%');

\echo '--- EXECUTE : Recherche Bayern ---'
EXECUTE recherche_evenements('%Bayern%');

DEALLOCATE recherche_evenements;


\echo '--- Statistiques des ventes par catégorie de billet pour un événement ---'
PREPARE stats_ventes_par_categorie (INT) AS
  SELECT b.categorie_billet, 
         COUNT(*) AS nombre_billets,
         SUM(b.prix_individuel) AS montant_total,
         ROUND(AVG(b.prix_individuel), 2) AS prix_moyen
  FROM Billet b
  WHERE b.id_even = $1 AND b.statut_billet != 'Annulé'
  GROUP BY b.categorie_billet
  ORDER BY montant_total DESC;

\echo '--- EXECUTE : Statistiques des ventes pour PSG vs Bayern Munich ---'
EXECUTE stats_ventes_par_categorie(11000);

\echo '--- EXECUTE : Statistiques des ventes pour PSG vs Manchester City ---'
EXECUTE stats_ventes_par_categorie(11001);

DEALLOCATE stats_ventes_par_categorie;


\echo '--- Liste des événements à venir (après la date actuelle) ---'
PREPARE evenements_a_venir AS
  SELECT id_even, nom_even, debut_even_jour, debut_even_heure, lieu,
         (debut_even_jour * 24 + debut_even_heure) - ((SELECT jour FROM TEMPS) * 24 + (SELECT heure FROM TEMPS)) AS heures_avant_debut
  FROM Evenement
  WHERE (debut_even_jour * 24 + debut_even_heure) > 
        ((SELECT jour FROM TEMPS) * 24 + (SELECT heure FROM TEMPS))
  ORDER BY debut_even_jour, debut_even_heure;

\echo '--- EXECUTE : Liste des événements à venir ---'
EXECUTE evenements_a_venir;

DEALLOCATE evenements_a_venir;


\echo '--- Top 5 des utilisateurs avec le plus de points de fidélité ---'
PREPARE top_utilisateurs_fideles AS
  SELECT id_utilisateur, nom, prenom, points_rewards
  FROM Utilisateur
  ORDER BY points_rewards DESC
  LIMIT 5;

\echo '--- EXECUTE : Top 5 des utilisateurs fidèles ---'
EXECUTE top_utilisateurs_fideles;

DEALLOCATE top_utilisateurs_fideles;


\echo '--- Insertion d''un nouvel utilisateur ---'
PREPARE inserer_utilisateur (VARCHAR, VARCHAR, VARCHAR, VARCHAR) AS
  INSERT INTO Utilisateur (email, nom, prenom, hash_mot_de_passe, date_inscription_jour, date_inscription_heure)
  VALUES ($1, $2, $3, $4, (SELECT jour FROM TEMPS), (SELECT heure FROM TEMPS))
  RETURNING id_utilisateur, email, nom, prenom, date_inscription_jour, date_inscription_heure;

\echo '--- EXECUTE : Insertion d''un nouvel utilisateur ---'
EXECUTE inserer_utilisateur('camille.dubois@example.com', 'Dubois', 'Camille', 'Paris2024!');

DEALLOCATE inserer_utilisateur;


\echo '--- Mise à jour des places disponibles pour un événement ---'
PREPARE update_event_capacity (INT, INT) AS
  UPDATE Evenement
  SET capacite_max = capacite_max + $2
  WHERE id_even = $1
  RETURNING id_even, nom_even, capacite_max;

\echo '--- EXECUTE : Augmentation de la capacité pour PSG vs Juventus ---'
EXECUTE update_event_capacity(11002, 10);

DEALLOCATE update_event_capacity;


\echo '--- Bilan des réservations confirmées et non confirmées ---'
PREPARE bilan_reservations AS
  SELECT
    COUNT(CASE WHEN r.date_confirmation_jour IS NOT NULL THEN 1 END) AS reservations_confirmees,
    COUNT(CASE WHEN r.date_confirmation_jour IS NULL THEN 1 END) AS reservations_non_confirmees,
    ROUND(AVG(CASE WHEN r.date_confirmation_jour IS NOT NULL 
        THEN (r.date_confirmation_jour*24 + r.date_confirmation_heure) - (r.date_resa_jour*24 + r.date_resa_heure)
        ELSE NULL END), 2) AS temps_moyen_confirmation_heures
  FROM Reservation r;

\echo '--- EXECUTE : Bilan des réservations ---'
EXECUTE bilan_reservations;

DEALLOCATE bilan_reservations;