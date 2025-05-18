-- Fonction qui retourne l'historique des billets pour un utilisateur donné

DROP FUNCTION IF EXISTS getHistoriqueBilletsUtilisateur(INT) CASCADE;

CREATE FUNCTION getHistoriqueBilletsUtilisateur(
    p_id_utilisateur INT
)
RETURNS TABLE (
    id_billet INT,
    nom_even VARCHAR,
    statut_billet statut_billet_enum,
    numero_siege INT,
    prix DECIMAL(10,2)
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        b.id_billet,
        e.nom_even,
        b.statut_billet,
        b.numero_siege,
        b.prix_individuel
    FROM Billet b
    JOIN Reservation r ON b.id_resa = r.id_resa
    JOIN Evenement e ON b.id_even = e.id_even
    WHERE r.id_utilisateur = p_id_utilisateur
    ORDER BY b.id_billet;
END;
$$;

\echo '--- Historique des billets pour un utilisateur donné ---'
SELECT * FROM getHistoriqueBilletsUtilisateur(1);
