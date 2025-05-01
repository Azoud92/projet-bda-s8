BEGIN;

-- Suppression des données précédentes
TRUNCATE TABLE 
    Billet,
    FileAttente,
    Reservation,
    UtilisateurCreneau,
    UtilisateurStatut,
    CreneauConnexion,
    Evenement,
    Phase,
    Statut,
    Utilisateur
RESTART IDENTITY CASCADE;

-- Chargement des CSV
\copy Utilisateur(id_utilisateur,email,nom,prenom,hash_mot_de_passe,date_inscription,points_rewards) FROM 'Utilisateur.csv' WITH (FORMAT csv, HEADER);
\copy Statut(nom_statut,description_statut) FROM 'Statut.csv' WITH (FORMAT csv, HEADER);
\copy Phase(nom_phase) FROM 'Phase.csv' WITH (FORMAT csv, HEADER);
\copy Evenement(id_even,id_even_parent,nom_even,debut_even,fin_even,lieu,capacite_max) FROM 'Evenement.csv' WITH (FORMAT csv, HEADER);
\copy CreneauConnexion(id_creneau,id_even,debut_creneau,fin_creneau,phase) FROM 'CreneauConnexion.csv' WITH (FORMAT csv, HEADER);
\copy UtilisateurCreneau(id_utilisateur,id_creneau) FROM 'UtilisateurCreneau.csv' WITH (FORMAT csv, HEADER);
\copy UtilisateurStatut(id_utilisateur,nom_statut,debut_acquisition,fin_acquisition) FROM 'UtilisateurStatut.csv' WITH (FORMAT csv, HEADER);
\copy Reservation(id_resa,id_utilisateur,date_resa,mode_paiement,date_confirmation,code_promo) FROM 'Reservation.csv' WITH (FORMAT csv, HEADER);
\copy Billet(id_billet,id_resa,id_even,categorie_billet,numero_siege,prix_individuel,statut_billet,nom_billet,prenom_billet) FROM 'Billet.csv' WITH (FORMAT csv, HEADER);

COMMIT;
