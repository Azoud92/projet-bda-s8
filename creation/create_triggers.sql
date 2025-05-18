-- Triggers

-- Suppression des triggers existants
DROP TRIGGER IF EXISTS check_capacite_evenement ON Billet;
DROP TRIGGER IF EXISTS update_points_fidelite ON Billet;
DROP TRIGGER IF EXISTS remove_points_fidelite ON Billet;
DROP TRIGGER IF EXISTS check_billet_nom_unique_insert ON Billet;
DROP TRIGGER IF EXISTS check_billet_nom_unique_update ON Billet;
DROP TRIGGER IF EXISTS check_conflit_horaire_billet ON Billet;
DROP TRIGGER IF EXISTS check_annulation_billet_24h ON Billet;
DROP TRIGGER IF EXISTS check_quota_utilisateur ON Billet;
DROP TRIGGER IF EXISTS verrou_modification_post_evenement ON Billet;
DROP TRIGGER IF EXISTS auto_attribuer_utilisateur_creneau_insert ON Billet;
DROP TRIGGER IF EXISTS auto_attribuer_utilisateur_creneau_update ON Billet;
DROP TRIGGER IF EXISTS maj_file_attente_trigger ON FileAttente;
DROP TRIGGER IF EXISTS verifier_place_file_insert ON FileAttente;
DROP TRIGGER IF EXISTS verifier_place_file_update ON FileAttente;
DROP TRIGGER IF EXISTS controle_temps_trigger ON TEMPS;
DROP TRIGGER IF EXISTS verifier_dates_reservation_insert ON Reservation;
DROP TRIGGER IF EXISTS verifier_dates_reservation_update ON Reservation;
DROP TRIGGER IF EXISTS expiration_reservation_apres_1h ON TEMPS;
DROP TRIGGER IF EXISTS check_billet_evenement_deja_commence ON Billet;
DROP TRIGGER IF EXISTS bloquer_modification_prix_billet_confirme ON Billet;
DROP TRIGGER IF EXISTS auto_confirmer_billets ON Reservation;
DROP TRIGGER IF EXISTS check_conflit_dates_evenement_insert ON Evenement;
DROP TRIGGER IF EXISTS check_conflit_dates_evenement_update ON Evenement;
DROP TRIGGER IF EXISTS auto_appliquer_reduction ON Billet;
DROP TRIGGER IF EXISTS verrou_modification_durant_evenement ON Billet;

-- Fonction retournant l'instant courant en heures cumulées depuis l'origine
CREATE OR REPLACE FUNCTION current_instant()
  RETURNS INTEGER AS $$
BEGIN
  RETURN (SELECT jour * 24 + heure FROM TEMPS);
END;
$$ LANGUAGE plpgsql;

-- Controle de la table TEMPS
CREATE OR REPLACE FUNCTION controle_temps() RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'UPDATE' THEN
    IF NEW.jour < OLD.jour THEN RAISE EXCEPTION 'Impossible';
    ELSIF NEW.jour = OLD.jour AND NEW.heure < OLD.heure
    THEN RAISE EXCEPTION 'Impossible';
    END IF;
  ELSIF TG_OP = 'INSERT' THEN
    IF (SELECT COUNT(*) FROM TEMPS) > 0 THEN RAISE EXCEPTION 'Impossible';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER controle_temps_trigger BEFORE UPDATE OR INSERT ON TEMPS
FOR EACH ROW
EXECUTE PROCEDURE controle_temps();

-- Vérification de la capacité d'un événement avant l'insertion d'un billet
CREATE OR REPLACE FUNCTION verifier_capacite_evenement()
RETURNS TRIGGER AS $$
BEGIN
  IF (
    SELECT COUNT(*) FROM Billet
    WHERE id_even = NEW.id_even
  ) >= (
    SELECT capacite_max FROM Evenement
    WHERE id_even = NEW.id_even
  ) THEN
    RAISE EXCEPTION 'Capacité maximale atteinte pour l''événement %', NEW.id_even;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_capacite_evenement
BEFORE INSERT ON Billet
FOR EACH ROW
EXECUTE PROCEDURE verifier_capacite_evenement();

-- Ajout des points Reward à l'utilisateur lors de la confirmation de billets
CREATE OR REPLACE FUNCTION ajouter_points_fidelite()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.statut_billet = 'Confirmé' AND OLD.statut_billet IS DISTINCT FROM 'Confirmé' THEN
    UPDATE Utilisateur
    SET points_rewards = points_rewards + NEW.prix_individuel
    WHERE id_utilisateur = (
      SELECT id_utilisateur
      FROM Reservation
      WHERE id_resa = NEW.id_resa
    );
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_points_fidelite
BEFORE UPDATE OF statut_billet ON Billet
FOR EACH ROW
EXECUTE PROCEDURE ajouter_points_fidelite();

-- Retrait des points Reward à l'utilisateur lors de l'annulation de billets
CREATE OR REPLACE FUNCTION retirer_points_fidelite()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.statut_billet = 'Confirmé' AND NEW.statut_billet IS DISTINCT FROM 'Confirmé' THEN
    UPDATE Utilisateur
    SET points_rewards = GREATEST(
      points_rewards - OLD.prix_individuel,
      0
    )
    WHERE id_utilisateur = (
      SELECT id_utilisateur
      FROM Reservation
      WHERE id_resa = OLD.id_resa
    );
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER remove_points_fidelite
BEFORE UPDATE OF statut_billet ON Billet
FOR EACH ROW
EXECUTE PROCEDURE retirer_points_fidelite();

-- Interdiction de réservation / modification de billets en double (même nom & prénom) pour un événement par un utilisateur
CREATE OR REPLACE FUNCTION verifier_unicite_nom_billet()
RETURNS TRIGGER AS $$
DECLARE
  user_id INT;
BEGIN
  -- On récup. l'utilisateur concerné via la réservation
  SELECT r.id_utilisateur INTO user_id
  FROM Reservation r
  WHERE r.id_resa = NEW.id_resa;

  -- Et on vérif. si un billet avec même nom & prénom pour un événement existe déjà
  -- en ignorant les billets déjà annulés
  IF EXISTS (
    SELECT 1
    FROM Billet b
    JOIN Reservation r ON b.id_resa = r.id_resa
    WHERE r.id_utilisateur = user_id
      AND b.id_even = NEW.id_even
      AND LOWER(b.nom_billet) = LOWER(NEW.nom_billet)
      AND LOWER(b.prenom_billet) = LOWER(NEW.prenom_billet)
      AND b.id_billet != NEW.id_billet
      AND b.statut_billet != 'Annulé'
  ) THEN
    RAISE EXCEPTION 'Un billet au nom de % % existe déjà pour cet événement.', NEW.prenom_billet, NEW.nom_billet;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_billet_nom_unique_insert
BEFORE INSERT ON Billet
FOR EACH ROW
EXECUTE PROCEDURE verifier_unicite_nom_billet();

CREATE TRIGGER check_billet_nom_unique_update
BEFORE UPDATE OF nom_billet, prenom_billet ON Billet
FOR EACH ROW
EXECUTE PROCEDURE verifier_unicite_nom_billet();

-- Interdiction de réservation de billets en double (même nom & prénom) pour des évén. qui se chevauchent par un utilisateur
CREATE OR REPLACE FUNCTION verifier_conflit_horaire_billet()
RETURNS TRIGGER AS $$
BEGIN
  -- On vérifie s'il existe un autre billet non annulé, au même nom & prénom, sur un événement qui chevauche celui en cours
  IF EXISTS (
    SELECT 1
    FROM Billet b
    JOIN Evenement e_exist ON b.id_even = e_exist.id_even
    JOIN Evenement e_nouveau ON e_nouveau.id_even = NEW.id_even
    WHERE LOWER(b.nom_billet) = LOWER(NEW.nom_billet)
      AND LOWER(b.prenom_billet) = LOWER(NEW.prenom_billet)
      AND b.statut_billet != 'Annulé'
      AND (
        (e_nouveau.debut_even_jour < e_exist.fin_even_jour
          OR (e_nouveau.debut_even_jour = e_exist.fin_even_jour
          AND e_nouveau.debut_even_heure < e_exist.fin_even_heure)
        )
        AND
        ( e_nouveau.fin_even_jour > e_exist.debut_even_jour
          OR (e_nouveau.fin_even_jour = e_exist.debut_even_jour
          AND e_nouveau.fin_even_heure > e_exist.debut_even_heure)
        )
      )
  ) THEN
    RAISE EXCEPTION
      'Impossible de réserver : % % a déjà un billet pour un autre événement au même horaire.',
      NEW.prenom_billet, NEW.nom_billet;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_conflit_horaire_billet
BEFORE INSERT ON Billet
FOR EACH ROW
EXECUTE PROCEDURE verifier_conflit_horaire_billet();

-- Interdiction de l'annulation de billets -24h avant l'événement
CREATE OR REPLACE FUNCTION verifier_annulation_billet_24h()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.statut_billet = 'Annulé' AND OLD.statut_billet IS DISTINCT FROM 'Annulé' THEN
    IF EXISTS (
      SELECT 1
      FROM Evenement e
      WHERE e.id_even = NEW.id_even
        -- on compare l'horaire de début en heures cumulées avec l'heure actuelle + 24h
        AND (e.debut_even_jour * 24 + e.debut_even_heure) < (current_instant() + 24)
    ) THEN
      RAISE EXCEPTION
        'Impossible d''annuler le billet : l''événement % commence dans moins de 24h.',
        NEW.id_even;
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_annulation_billet_24h
BEFORE UPDATE OF statut_billet ON Billet
FOR EACH ROW
EXECUTE PROCEDURE verifier_annulation_billet_24h();

-- Vérification des règles de quota pour les réservations selon le statut Accor de l'utilisateur
CREATE OR REPLACE FUNCTION verifier_quota_utilisateur()
RETURNS TRIGGER AS $$
DECLARE
  user_id INT;
  resa_date INT;
  statut_utilisateur VARCHAR(50);
  quota_max INT;
  total_billets_utilisateur INT;
BEGIN
  -- On récup. l'utilisateur lié au billet et la date de réservation
  SELECT
    r.id_utilisateur,
    (r.date_resa_jour * 24 + r.date_resa_heure)
  INTO
    user_id,
    resa_date
  FROM Reservation r
  WHERE r.id_resa = NEW.id_resa;

  -- On récup. le statut Accor actif de l'utilisateur (celui en cours de validité)
  SELECT us.nom_statut
  INTO statut_utilisateur
  FROM UtilisateurStatut us
  WHERE us.id_utilisateur = user_id
    AND resa_date BETWEEN
        (us.debut_acquisition_jour * 24 + us.debut_acquisition_heure)
      AND
        (us.fin_acquisition_jour * 24 + us.fin_acquisition_heure)
  LIMIT 1;

  IF statut_utilisateur IS NULL THEN
    RAISE EXCEPTION 'Statut Accor introuvable ou inactif pour l''utilisateur %.', user_id;
  END IF;

  -- Pour chaque règle applicable à l'événement + statut Accor de l'utilisateur
  FOR quota_max IN
    SELECT q.nb_max_places_par_utilisateur
    FROM RegleResa r
    JOIN RegleQuota q ON q.id_regle = r.id_regle
    JOIN RegleResaEvenement re ON re.id_regle = r.id_regle
    JOIN RegleResaStatut rs ON rs.id_regle = r.id_regle
    WHERE re.id_even = NEW.id_even
      AND rs.nom_statut = statut_utilisateur
  LOOP
    -- Nombre de billets actifs (hors "Annulé") que l'utilisateur a déjà pour cet événement
    SELECT COUNT(*)
    INTO total_billets_utilisateur
    FROM Billet b
    JOIN Reservation r ON r.id_resa = b.id_resa
    WHERE r.id_utilisateur = user_id
      AND b.id_even = NEW.id_even
      AND b.statut_billet != 'Annulé';

    IF total_billets_utilisateur >= quota_max THEN
      RAISE EXCEPTION
        'Quota dépassé pour % (% - statut %), événement % : max % billets.',
        user_id, NEW.nom_billet, statut_utilisateur, NEW.id_even, quota_max;
    END IF;
  END LOOP;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_quota_utilisateur
BEFORE INSERT ON Billet
FOR EACH ROW
EXECUTE PROCEDURE verifier_quota_utilisateur();

-- Interdiction de modification d'un billet après la date de fin de l'événement
CREATE OR REPLACE FUNCTION interdire_modification_post_evenement()
RETURNS TRIGGER AS $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM Evenement e
    WHERE e.id_even = NEW.id_even
      AND (e.fin_even_jour * 24 + e.fin_even_heure) < current_instant()
  ) THEN
    RAISE EXCEPTION
      'Impossible de modifier ce billet : l''événement % est déjà terminé.', NEW.id_even;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER verrou_modification_post_evenement
BEFORE UPDATE ON Billet
FOR EACH ROW
EXECUTE PROCEDURE interdire_modification_post_evenement();

-- Attribution automatique d'un créneau à l'utilisateur (avec répartition équilibrée)
CREATE OR REPLACE FUNCTION attribuer_utilisateur_creneau()
RETURNS TRIGGER AS $$
DECLARE
  user_id INT;
  id_evenement INT := NEW.id_even;
  id_creneau_sel INT;
BEGIN
  -- On ignore les billets annulés
  IF NEW.statut_billet = 'Annulé' THEN
    RETURN NEW;
  END IF;

  -- On récup. l'utilisateur depuis la réservation
  SELECT r.id_utilisateur INTO user_id
  FROM Reservation r
  WHERE r.id_resa = NEW.id_resa;

  -- Si un créneau est déjà attribué à cet utilisateur pour cet événement, on ne fait rien
  IF EXISTS (
    SELECT 1
    FROM UtilisateurCreneau uc
    JOIN CreneauConnexion cc ON uc.id_creneau = cc.id_creneau
    WHERE uc.id_utilisateur = user_id
      AND cc.id_even = id_evenement
  ) THEN
    RETURN NEW;
  END IF;

  -- On choisit le créneau de l'événement avec le moins d'utilisateurs assignés
  SELECT cc.id_creneau INTO id_creneau_sel
  FROM CreneauConnexion cc
  LEFT JOIN UtilisateurCreneau uc ON cc.id_creneau = uc.id_creneau
  WHERE cc.id_even = id_evenement
  GROUP BY cc.id_creneau
  ORDER BY COUNT(uc.id_utilisateur) ASC, (cc.debut_creneau_jour * 24 + cc.debut_creneau_heure) ASC
  LIMIT 1;

  -- Si aucun créneau trouvé, on bloque
  IF id_creneau_sel IS NULL THEN
    RAISE EXCEPTION
      'Aucun créneau disponible pour l''événement %.', id_evenement;
  END IF;

  -- Attribution du créneau
  INSERT INTO UtilisateurCreneau(id_utilisateur, id_creneau)
  VALUES (user_id, id_creneau_sel);

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER auto_attribuer_utilisateur_creneau_insert
AFTER INSERT ON Billet
FOR EACH ROW
EXECUTE PROCEDURE attribuer_utilisateur_creneau();

CREATE TRIGGER auto_attribuer_utilisateur_creneau_update
AFTER UPDATE OF statut_billet ON Billet
FOR EACH ROW
WHEN (NEW.statut_billet IS DISTINCT FROM OLD.statut_billet)
EXECUTE PROCEDURE attribuer_utilisateur_creneau();

-- Mise à jour automatique des places dans la file d'attente
CREATE OR REPLACE FUNCTION maj_file_attente_apres_sortie()
RETURNS TRIGGER AS $$
BEGIN
  -- Décale les numéros de place de tous ceux après l'utilisateur supprimé
  UPDATE FileAttente
  SET numero_place_file = numero_place_file - 1
  WHERE id_even = OLD.id_even
    AND numero_place_file > OLD.numero_place_file;

  RETURN OLD;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER maj_file_attente_trigger
AFTER DELETE ON FileAttente
FOR EACH ROW
EXECUTE PROCEDURE maj_file_attente_apres_sortie();

-- Vérification de la validité du numéro de place dans la file d'attente
CREATE OR REPLACE FUNCTION verifier_coherence_place_file()
RETURNS TRIGGER AS $$
DECLARE
  nb_max_place INT;
BEGIN
  -- On récup. la plus grande place actuelle pour cet événement
  SELECT COALESCE(MAX(numero_place_file), 0)
  INTO nb_max_place
  FROM FileAttente
  WHERE id_even = NEW.id_even
    AND (TG_OP = 'INSERT' OR id_file != NEW.id_file); 

  -- Vérifie que la place n'est pas déjà prise
  IF EXISTS (
    SELECT 1 FROM FileAttente
    WHERE id_even = NEW.id_even
      AND numero_place_file = NEW.numero_place_file
      AND (TG_OP = 'INSERT' OR id_file != NEW.id_file)
  ) THEN
    RAISE EXCEPTION
      'Le numéro de place % est déjà occupé pour l''événement %.',
      NEW.numero_place_file, NEW.id_even;
  END IF;

  -- On vérif. qu'on ne saute pas de numéro
  IF NEW.numero_place_file > nb_max_place + 1 THEN
    RAISE EXCEPTION
      'Le numéro de place % est trop élevé pour l''événement % : maximum actuel = %.',
      NEW.numero_place_file, NEW.id_even, nb_max_place;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- À l'insertion
CREATE TRIGGER verifier_place_file_insert
BEFORE INSERT ON FileAttente
FOR EACH ROW
EXECUTE PROCEDURE verifier_coherence_place_file();

-- À la mise à jour
CREATE TRIGGER verifier_place_file_update
BEFORE UPDATE OF numero_place_file ON FileAttente
FOR EACH ROW
EXECUTE PROCEDURE verifier_coherence_place_file();

-- Vérification que la date de confirmation est postérieure à la date de réservation
CREATE OR REPLACE FUNCTION verifier_dates_reservation()
RETURNS trigger AS $$
BEGIN
  IF NEW.date_confirmation_jour IS NOT NULL
     AND ((NEW.date_confirmation_jour * 24 + NEW.date_confirmation_heure)
          < (NEW.date_resa_jour * 24 + NEW.date_resa_heure)) THEN
    RAISE EXCEPTION
      'La date de confirmation doit être postérieure ou égale à la date de réservation.';
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- À l'insertion
CREATE TRIGGER verifier_dates_reservation_insert
BEFORE INSERT ON Reservation
FOR EACH ROW
EXECUTE PROCEDURE verifier_dates_reservation();

-- À la mise à jour
CREATE TRIGGER verifier_dates_reservation_update
BEFORE UPDATE OF date_resa_jour, date_resa_heure, date_confirmation_jour, date_confirmation_heure ON Reservation
FOR EACH ROW
EXECUTE PROCEDURE verifier_dates_reservation();

-- Expiration des réservations anciennes qui n'ont pas été confirmées après 1 heure
CREATE OR REPLACE FUNCTION expiration_reservation()
RETURNS trigger AS $$
BEGIN
  UPDATE Billet
  SET statut_billet = 'Annulé'
  FROM Reservation r
  WHERE Billet.id_resa = r.id_resa
    AND Billet.statut_billet = 'Réservé'
    AND r.date_confirmation_jour IS NULL
    -- la date de réservation est plus ancienne que 1 heure
    AND (r.date_resa_jour * 24 + r.date_resa_heure) < (current_instant() - 1);
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER expiration_reservation_apres_1h
AFTER UPDATE ON TEMPS
FOR EACH ROW
EXECUTE PROCEDURE expiration_reservation();

-- Vérification que l'événement n'a pas déjà commencé avant d'inscrire un billet
CREATE OR REPLACE FUNCTION verifier_billet_evenement_deja_commence()
RETURNS trigger AS $$
DECLARE
   event_start INTEGER;
BEGIN
   -- On calcule l'instant de début de l'événement en heures cumulées
   SELECT (debut_even_jour * 24 + debut_even_heure)
   INTO event_start
     FROM Evenement
    WHERE id_even = NEW.id_even;

   -- Vérifie si l'événement a déjà commencé
   IF current_instant() >= event_start THEN
      RAISE EXCEPTION
        'Impossible d''inscrire un billet : l''événement % a déjà commencé.',
        NEW.id_even;
   END IF;
   
   RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_billet_evenement_deja_commence
BEFORE INSERT ON Billet
FOR EACH ROW
EXECUTE PROCEDURE verifier_billet_evenement_deja_commence();

-- Interdiction de modification du prix individuel d'un billet confirmé
CREATE OR REPLACE FUNCTION bloquer_modification_prix_billet_confirme()
RETURNS trigger AS $$
BEGIN
  IF OLD.prix_individuel <> NEW.prix_individuel AND OLD.statut_billet = 'Confirmé' THEN
      RAISE EXCEPTION 'Modification du prix individuel interdite pour un billet confirmé (id_billet = %).', OLD.id_billet;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER bloquer_modification_prix_billet_confirme
BEFORE UPDATE OF prix_individuel ON Billet
FOR EACH ROW
EXECUTE PROCEDURE bloquer_modification_prix_billet_confirme();

-- Confirme les billets d'une réservation lorsque la date de confirmation est définie
CREATE OR REPLACE FUNCTION confirmer_billets_apres_confirmation_resa()
RETURNS trigger AS $$
BEGIN
  -- Vérifie si la date de confirmation a été définie et que l'ancienne valeur était NULL
  IF NEW.date_confirmation_jour IS NOT NULL
     AND OLD.date_confirmation_jour IS NULL THEN
    -- Met à jour le statut des billets associés à la réservation
    UPDATE Billet
    SET statut_billet = 'Confirmé'
    WHERE id_resa = NEW.id_resa
      AND statut_billet = 'Réservé';
  END IF;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER auto_confirmer_billets
AFTER UPDATE OF date_resa_jour, date_resa_heure, date_confirmation_jour, date_confirmation_heure ON Reservation
FOR EACH ROW
WHEN (NEW.date_confirmation_jour IS NOT NULL)
EXECUTE PROCEDURE confirmer_billets_apres_confirmation_resa();

-- Vérification de la cohérence des dates d'un événement par rapport à son parent
CREATE OR REPLACE FUNCTION verifier_conflit_dates_evenement()
RETURNS trigger AS $$
DECLARE
    parent_debut INT;
    parent_fin INT;
BEGIN
  -- Vérifie si l'événement a un parent
  IF NEW.id_even_parent IS NOT NULL THEN
      -- Récupère l’instant de début et de fin de l'événement parent en heures cumulées
      SELECT
        (debut_even_jour * 24 + debut_even_heure),
        (fin_even_jour * 24 + fin_even_heure)
      INTO
        parent_debut, parent_fin
      FROM Evenement
      WHERE id_even = NEW.id_even_parent;

      -- Vérifie si les dates du sous-événement sont incluses dans celles de l'événement parent
      IF (NEW.debut_even_jour * 24 + NEW.debut_even_heure) < parent_debut
         OR (NEW.fin_even_jour * 24 + NEW.fin_even_heure) > parent_fin THEN
          RAISE EXCEPTION
            'Les dates du sous-événement (id_even = %) doivent être incluses dans celles de l''événement parent (id_even_parent = %).',
            NEW.id_even, NEW.id_even_parent;
      END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER check_conflit_dates_evenement_insert
BEFORE INSERT ON Evenement
FOR EACH ROW
EXECUTE PROCEDURE verifier_conflit_dates_evenement();

CREATE TRIGGER check_conflit_dates_evenement_update
BEFORE UPDATE OF debut_even_jour, debut_even_heure, fin_even_jour, fin_even_heure ON Evenement
FOR EACH ROW
EXECUTE PROCEDURE verifier_conflit_dates_evenement();

-- Application des réductions tarifaires basées sur le temps défini dans la table TEMPS
CREATE OR REPLACE FUNCTION appliquer_reduction_tarif()
RETURNS TRIGGER AS $$
DECLARE
  id_utilisateur INT;
  points_utilisateur INT;
  pourcentage_reduction DECIMAL(5,2);
  prix_initial DECIMAL(10,2);
BEGIN
  -- On récupere l'utilisateur et ses points de fidélité
  SELECT r.id_utilisateur, u.points_rewards INTO id_utilisateur, points_utilisateur
  FROM Reservation r
  JOIN Utilisateur u ON r.id_utilisateur = u.id_utilisateur
  WHERE r.id_resa = NEW.id_resa;
  
  -- On vérifie si il y a des réductions applicables
  SELECT rt.pourcentage_reduction INTO pourcentage_reduction
  FROM RegleTarif rt
  JOIN RegleResaEvenement rre ON rt.id_regle = rre.id_regle
  WHERE rre.id_even = NEW.id_even
    AND points_utilisateur >= rt.seuil_minimum
    AND (rt.date_expiration_jour * 24 + rt.date_expiration_heure) > current_instant()
  ORDER BY rt.pourcentage_reduction DESC
  LIMIT 1;
  
  -- On applique la réduction si elle est applicable
  IF pourcentage_reduction IS NOT NULL AND NEW.statut_billet = 'Réservé' THEN
    prix_initial := NEW.prix_individuel;
    NEW.prix_individuel := prix_initial * (1 - pourcentage_reduction / 100);
  END IF;
  
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER auto_appliquer_reduction
BEFORE INSERT ON Billet
FOR EACH ROW
EXECUTE PROCEDURE appliquer_reduction_tarif();

-- Interdiction de modifier un billet pendant la durée de l'événement
CREATE OR REPLACE FUNCTION interdire_modification_durant_evenement()
RETURNS TRIGGER AS $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM Evenement e
    WHERE e.id_even = NEW.id_even
      AND current_instant() 
          BETWEEN (e.debut_even_jour * 24 + e.debut_even_heure)
              AND (e.fin_even_jour * 24 + e.fin_even_heure)
  ) THEN
    RAISE EXCEPTION
      'Impossible de modifier ce billet : l''événement % est en cours.', NEW.id_even;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER verrou_modification_durant_evenement
BEFORE UPDATE ON Billet
FOR EACH ROW
EXECUTE PROCEDURE interdire_modification_durant_evenement();