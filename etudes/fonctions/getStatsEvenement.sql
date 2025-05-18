-- Fonction qui retourne des statistiques globales pour un événement donné

DROP FUNCTION IF EXISTS getStatsEvenement(INT) CASCADE;

CREATE FUNCTION getStatsEvenement(
    p_id_even INT
)
RETURNS TABLE (
    id_even INT,
    nom_even VARCHAR,
    capacite INT,
    nb_billets_total INT,
    nb_billets_confirmes INT,
    nb_billets_annules INT,
    nb_file_attente INT,
    taux_remplissage DECIMAL(5,2),
    prix_moyen_confirmes DECIMAL(10,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        e.id_even,
        e.nom_even,
        e.capacite_max,
        COUNT(b.id_billet)::INT AS nb_billets_total,
        COUNT(CASE WHEN b.statut_billet = 'Confirmé' THEN 1 END)::INT AS nb_billets_confirmes,
        COUNT(CASE WHEN b.statut_billet = 'Annulé' THEN 1 END)::INT AS nb_billets_annules,
        (SELECT COUNT(*) FROM FileAttente f WHERE f.id_even = e.id_even)::INT AS nb_file_attente,
        ROUND(
            (COUNT(CASE WHEN b.statut_billet = 'Confirmé' THEN 1 END)::DECIMAL / e.capacite_max) * 100,
            2
        ) AS taux_remplissage,
        ROUND(
            AVG(CASE WHEN b.statut_billet = 'Confirmé' THEN b.prix_individuel END)::DECIMAL,
            2
        ) AS prix_moyen_confirmes
    FROM Evenement e
    LEFT JOIN Billet b ON b.id_even = e.id_even
    WHERE e.id_even = p_id_even
    GROUP BY e.id_even, e.nom_even, e.capacite_max;
END;
$$;

\echo '--- Statistiques globales pour un événement ---'
SELECT * FROM getStatsEvenement(1);
