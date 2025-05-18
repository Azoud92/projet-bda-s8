-- Fonction qui retourne la file d'attente pour un événement donné

DROP FUNCTION IF EXISTS getFileAttenteEvenement(INT) CASCADE;

CREATE FUNCTION getFileAttenteEvenement(
    p_id_even INT
)
RETURNS TABLE (
    id_file INT,
    id_utilisateur INT,
    nom VARCHAR,
    prenom VARCHAR,
    numero_place INT,
    jour_inscription INT,
    heure_inscription INT
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        f.id_file,
        u.id_utilisateur,
        u.nom,
        u.prenom,
        f.numero_place_file,
        f.date_inscription_file_jour,
        f.date_inscription_file_heure
    FROM FileAttente f
    JOIN Utilisateur u ON f.id_utilisateur = u.id_utilisateur
    WHERE f.id_even = p_id_even
    ORDER BY f.numero_place_file;
END;
$$;

\echo '--- File d\'attente pour un événement ---'
SELECT * FROM getFileAttenteEvenement(4);
