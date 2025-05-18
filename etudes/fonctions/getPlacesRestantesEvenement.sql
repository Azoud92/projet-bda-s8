-- Fonction qui retourne le nombre de places restantes pour un événement

DROP FUNCTION IF EXISTS getPlacesRestantesEvenement(INT) CASCADE;

CREATE FUNCTION getPlacesRestantesEvenement(
    p_id_even INT
)
RETURNS TABLE (
    id_even INT,
    nom_even VARCHAR,
    capacite_max INT,
    billets_confirmes INT,
    places_restantes INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        e.id_even,
        e.nom_even,
        e.capacite_max,
        COUNT(b.id_billet)::INT AS billets_confirmes,
        (e.capacite_max - COUNT(b.id_billet))::INT AS places_restantes
    FROM Evenement e
    LEFT JOIN Billet b ON b.id_even = e.id_even AND b.statut_billet != 'Annulé'
    WHERE e.id_even = p_id_even
    GROUP BY e.id_even, e.nom_even, e.capacite_max;
END;
$$;

\echo '--- Nombre de places restantes pour un événement ---'
SELECT * FROM getPlacesRestantesEvenement(9);
