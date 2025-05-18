-- Fonction qui retourne les créneaux d'un événement et le nombre d'utilisateurs affectés

DROP FUNCTION IF EXISTS getCreneauxOccupationEvenement(INT) CASCADE;

CREATE FUNCTION getCreneauxOccupationEvenement(
    p_id_even INT
)
RETURNS TABLE (
    id_creneau INT,
    debut_jour INT,
    debut_heure INT,
    fin_jour INT,
    fin_heure INT,
    phase VARCHAR,
    nb_utilisateurs INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        cc.id_creneau,
        cc.debut_creneau_jour,
        cc.debut_creneau_heure,
        cc.fin_creneau_jour,
        cc.fin_creneau_heure,
        cc.phase,
        COUNT(uc.id_utilisateur)::INT AS nb_utilisateurs
    FROM CreneauConnexion cc
    LEFT JOIN UtilisateurCreneau uc ON cc.id_creneau = uc.id_creneau
    WHERE cc.id_even = p_id_even
    GROUP BY cc.id_creneau;
END;
$$;

\echo '--- Créneaux de l\'événement avec nombre d\'utilisateurs affectés ---'
SELECT * FROM getCreneauxOccupationEvenement(3);
