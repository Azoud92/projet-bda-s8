-- Requêtes de démonstration :

\echo '--- Nombre de billets confirmés par événement ---'
SELECT e.nom_even, COUNT(*) AS nb_billets_confirmes
FROM Billet b
JOIN Evenement e ON b.id_even = e.id_even
WHERE b.statut_billet = 'Confirmé'
GROUP BY e.nom_even
ORDER BY nb_billets_confirmes DESC;

\echo '--- 10 prochaines phase d\'un événement non encore commencé ---'
SELECT e.nom_even, p.nom_phase, cc.debut_creneau_jour, cc.debut_creneau_heure
FROM CreneauConnexion cc
JOIN Phase p ON cc.phase = p.nom_phase
JOIN Evenement e ON e.id_even = cc.id_even
WHERE (cc.debut_creneau_jour * 24 + cc.debut_creneau_heure) > current_instant()
ORDER BY cc.debut_creneau_jour, cc.debut_creneau_heure
LIMIT 10;

\echo '--- Top utilisateurs par points fidélité ---'
SELECT id_utilisateur, nom, prenom, points_rewards
FROM Utilisateur
WHERE points_rewards > 0
ORDER BY points_rewards DESC
LIMIT 10;

\echo '--- Réservations confirmées et leurs billets ---'
SELECT r.id_resa, u.nom, u.prenom, b.id_billet, b.statut_billet
FROM Reservation r
JOIN Utilisateur u ON r.id_utilisateur = u.id_utilisateur
JOIN Billet b ON r.id_resa = b.id_resa
WHERE r.date_confirmation_jour IS NOT NULL;

\echo '--- Nombre de billets annulés par événement ---'
SELECT e.nom_even, COUNT(*) AS nb_annules
FROM Billet b
JOIN Evenement e ON b.id_even = e.id_even
WHERE b.statut_billet = 'Annulé'
GROUP BY e.nom_even
ORDER BY nb_annules DESC;

\echo '--- Sous-événements liés à un événement parent ---'
SELECT e.id_even, e.nom_even, p.nom_even AS parent
FROM Evenement e
JOIN Evenement p ON e.id_even_parent = p.id_even
ORDER BY p.nom_even, e.nom_even;
