-- Fonction qui retourne les utilisateurs ayant un statut actif à une date donnée

DROP FUNCTION IF EXISTS getUtilisateursAvecStatutActif(INT, INT) CASCADE;

CREATE FUNCTION getUtilisateursAvecStatutActif(
    p_jour INT,
    p_heure INT
)
RETURNS TABLE (
    id_utilisateur INT,
    nom VARCHAR,
    prenom VARCHAR,
    nom_statut VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT u.id_utilisateur, u.nom, u.prenom, us.nom_statut
    FROM Utilisateur u
    JOIN UtilisateurStatut us ON u.id_utilisateur = us.id_utilisateur
    WHERE (p_jour * 24 + p_heure) BETWEEN
          (us.debut_acquisition_jour * 24 + us.debut_acquisition_heure)
          AND
          (us.fin_acquisition_jour * 24 + us.fin_acquisition_heure);
END;
$$;

\echo '--- Utilisateurs ayant un statut actif au temps donné ---'
SELECT * FROM getUtilisateursAvecStatutActif(1000, 12);
