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

-- Vérification de la capacité d'un événement avant l'insertion d'un billet
CREATE OR REPLACE FUNCTION verifier_capacite_evenement()
RETURNS TRIGGER AS $$
BEGIN
  IF (
    SELECT COUNT(*) FROM Billet
    WHERE id_evenement = NEW.id_evenement
  ) >= (
    SELECT capacite_max FROM Evenement
    WHERE id_evenement = NEW.id_evenement
  ) THEN
    RAISE EXCEPTION 'Capacité maximale atteinte pour l''événement %', NEW.id_evenement;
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
    SET points_fidelite = points_fidelite + NEW.prix
    WHERE id_utilisateur = (
      SELECT id_utilisateur
      FROM Reservation
      WHERE id_reservation = NEW.id_reservation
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
    SET points_fidelite = GREATEST(
      points_fidelite - OLD.prix,
      0
    )
    WHERE id_utilisateur = (
      SELECT id_utilisateur
      FROM Reservation
      WHERE id_reservation = OLD.id_reservation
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
  id_utilisateur INT;
BEGIN
  -- On récup. l'utilisateur concerné via la réservation
  SELECT r.id_utilisateur INTO id_utilisateur
  FROM Reservation r
  WHERE r.id_resa = NEW.id_resa;

  -- Et on vérif. si un billet avec même nom & prénom pour un événement existe déjà
  -- en ignorant les billets déjà annulés
  IF EXISTS (
    SELECT 1
    FROM Billet b
    JOIN Reservation r ON b.id_resa = r.id_resa
    WHERE r.id_utilisateur = id_utilisateur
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
        e_nouveau.debut_even < e_exist.fin_even AND
        e_nouveau.fin_even > e_exist.debut_even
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
        AND e.debut_even < (CURRENT_TIMESTAMP + INTERVAL '24 hours')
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
  id_utilisateur INT;
  statut_utilisateur VARCHAR(50);
  quota_max INT;
  total_billets_utilisateur INT;
BEGIN
  -- On récup. l'utilisateur lié au billet
  SELECT r.id_utilisateur INTO id_utilisateur
  FROM Reservation r
  WHERE r.id_resa = NEW.id_resa;

  -- On récup. le statut Accor actif de l'utilisateur (celui en cours de validité)
  SELECT us.nom_statut INTO statut_utilisateur
  FROM UtilisateurStatut us
  WHERE us.id_utilisateur = id_utilisateur
    AND CURRENT_TIMESTAMP BETWEEN us.debut_acquisition AND us.fin_acquisition
  LIMIT 1;

  IF statut_utilisateur IS NULL THEN
    RAISE EXCEPTION 'Statut Accor introuvable ou inactif pour l''utilisateur %.', id_utilisateur;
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
    SELECT COUNT(*) INTO total_billets_utilisateur
    FROM Billet b
    JOIN Reservation r ON r.id_resa = b.id_resa
    WHERE r.id_utilisateur = id_utilisateur
      AND b.id_even = NEW.id_even
      AND b.statut_billet != 'Annulé';

    IF total_billets_utilisateur >= quota_max THEN
      RAISE EXCEPTION 'Quota dépassé pour % (% - statut %), événement % : max % billets.',
        id_utilisateur, NEW.nom_billet, statut_utilisateur, NEW.id_even, quota_max;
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
      AND e.fin_even < CURRENT_TIMESTAMP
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
  id_utilisateur INT;
  id_evenement INT := NEW.id_even;
  id_creneau_sel INT;
BEGIN
  -- On ignore les billets annulés
  IF NEW.statut_billet = 'Annulé' THEN
    RETURN NEW;
  END IF;

  -- On récup. l'utilisateur depuis la réservation
  SELECT r.id_utilisateur INTO id_utilisateur
  FROM Reservation r
  WHERE r.id_resa = NEW.id_resa;

  -- Si un créneau est déjà attribué à cet utilisateur pour cet événement, on ne fait rien
  IF EXISTS (
    SELECT 1
    FROM UtilisateurCreneau uc
    JOIN CreneauConnexion cc ON uc.id_creneau = cc.id_creneau
    WHERE uc.id_utilisateur = id_utilisateur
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
  ORDER BY COUNT(uc.id_utilisateur) ASC, cc.debut_creneau ASC
  LIMIT 1;

  -- Si aucun créneau trouvé, on bloque
  IF id_creneau_sel IS NULL THEN
    RAISE EXCEPTION
      'Aucun créneau disponible pour l''événement %.', id_evenement;
  END IF;

  -- Attribution du créneau
  INSERT INTO UtilisateurCreneau(id_utilisateur, id_creneau)
  VALUES (id_utilisateur, id_creneau_sel);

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

-- Mise à jour automatique des places dans la file d’attente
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

-- Controle de la table TEMPS
CREATE OR REPLACE FUNCTION controle_temps() RETURNS TRIGGER AS $$
BEGIN
  IF TG_OPNAME = ’UPDATE’ THEN
    IF NEW.jour < OLD.jour THEN RAISE EXCEPTION ’Impossible’;
    ELSIF NEW.jour = OLD.jour AND NEW.heure < OLD.heure
    THEN RAISE EXCEPTION ’Impossible’;
    END IF;
  ELSIF TG_OPNAME = ’INSERT’ THEN
    IF (SELECT COUNT(*) FROM TEMPS) > 0 THEN RAISE EXCEPTION ’Impossible’;
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER controle_temps_trigger BEFORE UPDATE OR INSERT ON TEMPS
FOR EACH ROW
EXECUTE PROCEDURE controle_temps();