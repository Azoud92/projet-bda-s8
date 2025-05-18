\echo '--- Test 1 : Confirmation de billet avant la date de réservation  ---'

-- On désactive les triggers qui posent problème pour les tests
ALTER TABLE Billet DISABLE TRIGGER check_quota_utilisateur;
ALTER TABLE Billet DISABLE TRIGGER auto_attribuer_utilisateur_creneau_insert;
ALTER TABLE TEMPS DISABLE TRIGGER controle_temps_trigger;

-- On nettoie les tables pour le test
TRUNCATE TEMPS, Billet, Reservation, Evenement, Utilisateur, UtilisateurStatut, Statut RESTART IDENTITY CASCADE;

-- On insére des données de test
INSERT INTO TEMPS (jour, heure) VALUES (200, 10);
INSERT INTO Statut (nom_statut, description_statut) VALUES ('Standard', 'Statut de base');

INSERT INTO Evenement (id_even, nom_even, debut_even_jour, debut_even_heure, fin_even_jour, fin_even_heure, lieu, capacite_max)
VALUES (9901, 'PSG vs Real Madrid', 210, 20, 210, 22, 'Parc des Princes', 10);

INSERT INTO Utilisateur (id_utilisateur, email, nom, prenom, hash_mot_de_passe) 
VALUES (9902, 'martin.dupont@gmail.com', 'Dupont', 'Martin', 'mdp123secure');

INSERT INTO UtilisateurStatut (id_utilisateur, nom_statut, debut_acquisition_jour, debut_acquisition_heure, fin_acquisition_jour, fin_acquisition_heure)
VALUES (9902, 'Standard', 100, 0, 300, 23);

INSERT INTO Reservation (id_resa, id_utilisateur, date_resa_jour, date_resa_heure, mode_paiement)
VALUES (9903, 9902, 200, 10, 'Carte Bancaire');

INSERT INTO Billet (id_billet, id_resa, id_even, categorie_billet, numero_siege, prix_individuel, statut_billet, nom_billet, prenom_billet)
VALUES (9904, 9903, 9901, 'Tribune', 1, 90.00, 'Réservé', 'Dupont', 'Martin');

-- On réactive le trigger de contrôle de temps
ALTER TABLE TEMPS ENABLE TRIGGER controle_temps_trigger;

BEGIN;
\echo '--- Tentative de confirmation avant la date de réservation ---';
-- Date de confirmation < date de resa
UPDATE Reservation SET date_confirmation_jour = 190, date_confirmation_heure = 8 WHERE id_resa = 9903;
ROLLBACK;


\echo '--- Test 2 : Dépassement de capacité d''un événement  ---'

-- On nettoie et on crée un nouvel événement avec une capacité max de 2
TRUNCATE Billet, Reservation, Evenement, Utilisateur, UtilisateurStatut RESTART IDENTITY CASCADE;

INSERT INTO Statut (nom_statut, description_statut) VALUES ('Standard', 'Statut de base')
ON CONFLICT (nom_statut) DO NOTHING;

INSERT INTO Evenement (id_even, nom_even, debut_even_jour, debut_even_heure, fin_even_jour, fin_even_heure, lieu, capacite_max)
VALUES (9910, 'PSG vs Olympique de Marseille (Loge VIP)', 220, 20, 220, 22, 'Parc des Princes', 2);

INSERT INTO Utilisateur (id_utilisateur, email, nom, prenom, hash_mot_de_passe) 
VALUES (9912, 'sophie.leroy@outlook.fr', 'Leroy', 'Sophie', 'psg4ever2023');

INSERT INTO UtilisateurStatut (id_utilisateur, nom_statut, debut_acquisition_jour, debut_acquisition_heure, fin_acquisition_jour, fin_acquisition_heure)
VALUES (9912, 'Standard', 100, 0, 300, 23);

INSERT INTO Reservation (id_resa, id_utilisateur, date_resa_jour, date_resa_heure, mode_paiement)
VALUES (9911, 9912, 210, 10, 'Carte Bancaire');

-- On insère 2 billets pour atteindre la capacité maximale
INSERT INTO Billet (id_billet, id_resa, id_even, categorie_billet, numero_siege, prix_individuel, statut_billet, nom_billet, prenom_billet)
VALUES 
(9912, 9911, 9910, 'VIP', 1, 250.00, 'Réservé', 'Leroy', 'Sophie'),
(9913, 9911, 9910, 'VIP', 2, 250.00, 'Réservé', 'Martin', 'Thomas');

BEGIN;
\echo '--- Tentative d''ajout d''un billet dépassant la capacité ---';
-- Ce 3e billet devrait être bloqué car capacité max = 2
INSERT INTO Billet (id_billet, id_resa, id_even, categorie_billet, numero_siege, prix_individuel, statut_billet, nom_billet, prenom_billet)
VALUES (9914, 9911, 9910, 'VIP', 3, 250.00, 'Réservé', 'Dubois', 'Julie');
ROLLBACK;


\echo '--- Test 3 : Modification du prix d''un billet confirmé  ---'

-- On désactive le trigger de mise à jour des créneaux
ALTER TABLE Billet DISABLE TRIGGER auto_attribuer_utilisateur_creneau_update;

-- On confirme les billets pour le test
UPDATE Billet SET statut_billet = 'Confirmé' WHERE id_billet IN (9912, 9913);

BEGIN;
\echo '--- Tentative de modification du prix d''un billet confirmé ---';
-- Tentative de modification du prix d'un billet confirmé
UPDATE Billet SET prix_individuel = 200.00 WHERE id_billet = 9912;
ROLLBACK;


\echo '--- Test 4 : Billets au même nom pour le même événement  ---'
BEGIN;
\echo '--- Tentative d''ajout d''un billet avec un nom déjà utilisé pour cet événement ---';
-- Ce billet doit être refusé car le nom "Leroy Sophie" existe déjà pour cet événement
INSERT INTO Billet (id_billet, id_resa, id_even, categorie_billet, numero_siege, prix_individuel, statut_billet, nom_billet, prenom_billet)
VALUES (9915, 9911, 9910, 'Standard', 4, 125.00, 'Réservé', 'Leroy', 'Sophie');
ROLLBACK;


\echo '--- Test 5 : Insertion d''un billet pour un événement déjà commencé  ---'
-- On avance le temps jusqu'à ce que l'événement ait commencé
ALTER TABLE TEMPS DISABLE TRIGGER controle_temps_trigger;
UPDATE TEMPS SET jour = 220, heure = 21;
ALTER TABLE TEMPS ENABLE TRIGGER controle_temps_trigger;

BEGIN;
\echo '--- Tentative d''ajout d''un billet pour un événement déjà commencé ---';
INSERT INTO Billet (id_billet, id_resa, id_even, categorie_billet, numero_siege, prix_individuel, statut_billet, nom_billet, prenom_billet)
VALUES (9916, 9911, 9910, 'Standard', 4, 125.00, 'Réservé', 'Moreau', 'Lucas');
ROLLBACK;


\echo '--- Test 6 : Modification d''un billet pendant l''événement ---'
BEGIN;
\echo '--- Tentative de modification d''un billet pendant l''événement ---';
-- Ce billet ne peut pas être modifié car l'événement est en cours
UPDATE Billet SET numero_siege = 10 WHERE id_billet = 9912;
ROLLBACK;


\echo '--- Test 7 : Annulation d''un billet moins de 24h avant l''événement  ---'
-- On recule le temps pour être moins de 24h avant l'événement
ALTER TABLE TEMPS DISABLE TRIGGER controle_temps_trigger;
UPDATE TEMPS SET jour = 219, heure = 22;
ALTER TABLE TEMPS ENABLE TRIGGER controle_temps_trigger;

BEGIN;
\echo '--- Tentative d''annulation d''un billet moins de 24h avant l''événement ---';
UPDATE Billet SET statut_billet = 'Annulé' WHERE id_billet = 9912;
ROLLBACK;