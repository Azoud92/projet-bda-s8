BEGIN;

-- Désactivation temporaire du trigger de contrôle de temps
ALTER TABLE TEMPS DISABLE TRIGGER controle_temps_trigger;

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
    Utilisateur,
    RegleResaEvenement,
    RegleResaStatut,
    RegleQuota,
    RegleTarif,
    RegleEchange,
    RegleAnnulation,
    RegleResa,
    TEMPS
RESTART IDENTITY CASCADE;

-- Chargement des CSV
\copy Utilisateur(id_utilisateur,email,nom,prenom,hash_mot_de_passe,date_inscription_jour,date_inscription_heure,points_rewards) FROM 'Utilisateur.csv' WITH (FORMAT csv, HEADER);
\copy Statut(nom_statut,description_statut) FROM 'Statut.csv' WITH (FORMAT csv, HEADER);
\copy Phase(nom_phase) FROM 'Phase.csv' WITH (FORMAT csv, HEADER);
\copy Evenement(id_even,id_even_parent,nom_even,debut_even_jour,debut_even_heure,fin_even_jour,fin_even_heure,lieu,capacite_max) FROM 'Evenement.csv' WITH (FORMAT csv, HEADER);
\copy CreneauConnexion(id_creneau,id_even,debut_creneau_jour,debut_creneau_heure,fin_creneau_jour,fin_creneau_heure,phase) FROM 'CreneauConnexion.csv' WITH (FORMAT csv, HEADER);
\copy UtilisateurCreneau(id_utilisateur,id_creneau) FROM 'UtilisateurCreneau.csv' WITH (FORMAT csv, HEADER);
\copy UtilisateurStatut(id_utilisateur,nom_statut,debut_acquisition_jour,debut_acquisition_heure,fin_acquisition_jour,fin_acquisition_heure) FROM 'UtilisateurStatut.csv' WITH (FORMAT csv, HEADER);
\copy Reservation(id_resa,id_utilisateur,date_resa_jour,date_resa_heure,mode_paiement,date_confirmation_jour,date_confirmation_heure,code_promo) FROM 'Reservation.csv' WITH (FORMAT csv, HEADER);
\copy Billet(id_billet,id_resa,id_even,categorie_billet,numero_siege,prix_individuel,statut_billet,nom_billet,prenom_billet) FROM 'Billet.csv' WITH (FORMAT csv, HEADER);
\copy TEMPS(jour,heure) FROM 'Temps.csv' WITH (FORMAT csv, HEADER);
\copy RegleResa(id_regle,libelle,description_regle) FROM 'RegleResa.csv' WITH (FORMAT csv, HEADER);
\copy RegleEchange(id_regle,plafond_revente,delai_revente_jour,delai_revente_heure) FROM 'RegleEchange.csv' WITH (FORMAT csv, HEADER);
\copy RegleAnnulation(id_regle,delai_annulation_jour,delai_annulation_heure,penalite_annulation,type_annulation) FROM 'RegleAnnulation.csv' WITH (FORMAT csv, HEADER);
\copy RegleTarif(id_regle,seuil_minimum,pourcentage_reduction,date_expiration_jour,date_expiration_heure) FROM 'RegleTarif.csv' WITH (FORMAT csv, HEADER);
\copy RegleQuota(id_regle,nb_max_places_par_utilisateur,nb_max_places_totales) FROM 'RegleQuota.csv' WITH (FORMAT csv, HEADER);
\copy RegleResaStatut(id_regle,nom_statut) FROM 'RegleResaStatut.csv' WITH (FORMAT csv, HEADER);
\copy RegleResaEvenement(id_regle,id_even) FROM 'RegleResaEvenement.csv' WITH (FORMAT csv, HEADER);
\copy FileAttente(id_file,id_even,id_utilisateur,numero_place_file,date_inscription_file_jour,date_inscription_file_heure) FROM 'FileAttente.csv' WITH (FORMAT csv, HEADER);

-- Réactivation du trigger de contrôle de temps
ALTER TABLE TEMPS ENABLE TRIGGER controle_temps_trigger;

COMMIT;

