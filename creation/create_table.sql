-- Fonctions utilitaires pour récupérer le jour et l'heure courants depuis la table TEMPS
CREATE OR REPLACE FUNCTION current_jour() RETURNS INTEGER AS $$
BEGIN
    RETURN (SELECT jour FROM TEMPS);
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION current_heure() RETURNS INTEGER AS $$
BEGIN
    RETURN (SELECT heure FROM TEMPS);
END;
$$ LANGUAGE plpgsql;

-- Suppression des tables existantes
DROP TABLE IF EXISTS Utilisateur CASCADE;
DROP TABLE IF EXISTS Statut CASCADE;
DROP TABLE IF EXISTS UtilisateurStatut CASCADE;
DROP TABLE IF EXISTS Reservation CASCADE;
DROP TABLE IF EXISTS Evenement CASCADE;
DROP TABLE IF EXISTS Billet CASCADE;
DROP TABLE IF EXISTS Phase CASCADE;
DROP TABLE IF EXISTS CreneauConnexion CASCADE;
DROP TABLE IF EXISTS UtilisateurCreneau CASCADE;
DROP TABLE IF EXISTS FileAttente CASCADE;
DROP TABLE IF EXISTS RegleResa CASCADE;
DROP TABLE IF EXISTS RegleResaStatut CASCADE;
DROP TABLE IF EXISTS RegleResaEvenement CASCADE;
DROP TABLE IF EXISTS RegleQuota CASCADE;
DROP TABLE IF EXISTS RegleTarif CASCADE;
DROP TABLE IF EXISTS RegleAnnulation CASCADE;
DROP TABLE IF EXISTS RegleEchange CASCADE;
DROP TABLE IF EXISTS TEMPS CASCADE;

-- Suppression des types énumérés
DROP TYPE IF EXISTS mode_paiement_enum CASCADE;
DROP TYPE IF EXISTS categorie_billet_enum CASCADE;
DROP TYPE IF EXISTS statut_billet_enum CASCADE;
DROP TYPE IF EXISTS type_annulation_enum CASCADE;

-- Création des types énumérés

-- Enumération des modes de paiement
CREATE TYPE mode_paiement_enum AS ENUM (
    'Carte Bancaire',
    'PayPal',
    'Apple Pay',
    'Google Pay',
    'Virement Bancaire',
    'Chèques Vacances',
    'Espèces'
);

-- Enumération des catégories de billets
CREATE TYPE categorie_billet_enum AS ENUM (
    'VIP',
    'Premium',
    'Standard',
    'Economique',
    'Loge',
    'Tribune'
);

-- Enumération des statuts de billets
CREATE TYPE statut_billet_enum AS ENUM (
    'Réservé',
    'Annulé',
    'Confirmé'
);

-- Enumération des types d'annulation
CREATE TYPE type_annulation_enum AS ENUM (
    'Standard',
    'Non remboursable'
);

-- Création des tables

-- Utilisateurs inscrits
CREATE TABLE Utilisateur (
    id_utilisateur SERIAL PRIMARY KEY,
    email VARCHAR(255) NOT NULL UNIQUE,
    nom VARCHAR(50) NOT NULL,
    prenom VARCHAR(50) NOT NULL,
    hash_mot_de_passe VARCHAR(255) NOT NULL,
    date_inscription_jour INT NOT NULL DEFAULT current_jour(),
    date_inscription_heure INT NOT NULL DEFAULT current_heure(),
    points_rewards INT NOT NULL DEFAULT 0,
    CONSTRAINT chk_points_rewards CHECK (points_rewards >= 0),
    CONSTRAINT chk_email_format CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$'),
    CONSTRAINT chk_inscription_jh_range CHECK (
        date_inscription_jour > 0
        AND date_inscription_heure >= 0 AND date_inscription_heure <= 23
    )
);

-- Statuts (ex : Silver, Gold, Platinium, Diamond, ...)
CREATE TABLE Statut (
    nom_statut VARCHAR(50) PRIMARY KEY,
    description_statut TEXT
);

-- Table de jointure entre Utilisateur et Statut
CREATE TABLE UtilisateurStatut (
    id_utilisateur INT REFERENCES Utilisateur(id_utilisateur) ON DELETE CASCADE,
    nom_statut VARCHAR(50) REFERENCES Statut(nom_statut) ON DELETE CASCADE,
    debut_acquisition_jour INT NOT NULL,
    debut_acquisition_heure INT NOT NULL,
    fin_acquisition_jour INT NOT NULL,
    fin_acquisition_heure INT NOT NULL,
    PRIMARY KEY (id_utilisateur, nom_statut),
    CONSTRAINT chk_dates_acquisition CHECK (
        (fin_acquisition_jour > debut_acquisition_jour)
        OR (fin_acquisition_jour = debut_acquisition_jour AND fin_acquisition_heure > debut_acquisition_heure)
    ),
    CONSTRAINT chk_acquisition_jh_range CHECK (
        debut_acquisition_jour > 0
        AND fin_acquisition_jour > 0
        AND debut_acquisition_heure >= 0 AND debut_acquisition_heure <= 23
        AND fin_acquisition_heure >= 0 AND fin_acquisition_heure <= 23
    )
);

-- Réservations d'événements
CREATE TABLE Reservation (
    id_resa SERIAL PRIMARY KEY,
    id_utilisateur INT NOT NULL REFERENCES Utilisateur(id_utilisateur) ON DELETE CASCADE,
    date_resa_jour INT NOT NULL DEFAULT current_jour(),
    date_resa_heure INT NOT NULL DEFAULT current_heure(),
    mode_paiement mode_paiement_enum NOT NULL,
    date_confirmation_jour INT,
    date_confirmation_heure INT,
    code_promo VARCHAR(50),
    CONSTRAINT chk_confirmation_date CHECK (
        date_confirmation_jour IS NULL
        OR (date_confirmation_jour > date_resa_jour)
        OR (date_confirmation_jour = date_resa_jour AND date_confirmation_heure > date_resa_heure)
    ),
    CONSTRAINT chk_resa_jh_range CHECK (
        date_resa_jour > 0
        AND date_resa_heure >= 0 AND date_resa_heure <= 23
        AND (date_confirmation_jour IS NULL OR date_confirmation_jour > 0)
        AND (date_confirmation_heure IS NULL OR (date_confirmation_heure >= 0 AND date_confirmation_heure <= 23))
    )
);

-- Événements

CREATE TABLE Evenement (
    id_even SERIAL PRIMARY KEY,
    id_even_parent INT REFERENCES Evenement(id_even) ON DELETE CASCADE,
    nom_even VARCHAR(100) NOT NULL,
    debut_even_jour INT NOT NULL,
    debut_even_heure INT NOT NULL,
    fin_even_jour INT NOT NULL,
    fin_even_heure INT NOT NULL,
    lieu VARCHAR(100) NOT NULL,
    capacite_max INT NOT NULL,
    CONSTRAINT chk_even_parent CHECK (id_even_parent IS NULL OR id_even_parent <> id_even),
    CONSTRAINT chk_dates_evenement CHECK (
        (fin_even_jour > debut_even_jour)
        OR (fin_even_jour = debut_even_jour AND fin_even_heure > debut_even_heure)
    ),
    CONSTRAINT chk_even_jh_range CHECK (
        debut_even_jour > 0
        AND fin_even_jour > 0
        AND debut_even_heure >= 0 AND debut_even_heure <= 23
        AND fin_even_heure >= 0 AND fin_even_heure <= 23
    ),
    CONSTRAINT chk_capacite_max CHECK (capacite_max > 0)
);

-- Billets émis pour les réservations
CREATE TABLE Billet (
    id_billet SERIAL PRIMARY KEY,
    id_resa INT NOT NULL REFERENCES Reservation(id_resa) ON DELETE CASCADE,
    id_even INT NOT NULL REFERENCES Evenement(id_even) ON DELETE CASCADE,
    categorie_billet categorie_billet_enum NOT NULL,
    numero_siege INT NOT NULL,
    prix_individuel DECIMAL(10, 2) NOT NULL,
    statut_billet statut_billet_enum NOT NULL,
    nom_billet VARCHAR(50) NOT NULL,
    prenom_billet VARCHAR(50) NOT NULL,
    CONSTRAINT chk_numero_siege CHECK (numero_siege > 0),
    CONSTRAINT chk_siege_unique UNIQUE (id_even, numero_siege),
    CONSTRAINT chk_prix_individuel CHECK (prix_individuel > 0)
);

-- Phases de l'événement (ex : Prévente, Vente, Dernière minute, ...)
CREATE TABLE Phase (
    nom_phase VARCHAR(50) PRIMARY KEY
);

-- Creneaux de connexion pour les réservations
CREATE TABLE CreneauConnexion (
    id_creneau SERIAL PRIMARY KEY,
    id_even INT NOT NULL REFERENCES Evenement(id_even) ON DELETE CASCADE,
    debut_creneau_jour INT NOT NULL,
    debut_creneau_heure INT NOT NULL,
    fin_creneau_jour INT NOT NULL,
    fin_creneau_heure INT NOT NULL,
    phase VARCHAR(50) NOT NULL REFERENCES Phase(nom_phase) ON DELETE CASCADE,
    CONSTRAINT chk_dates_creneau CHECK (
        (fin_creneau_jour > debut_creneau_jour)
        OR (fin_creneau_jour = debut_creneau_jour AND fin_creneau_heure > debut_creneau_heure)
    ),
    CONSTRAINT chk_creneau_jh_range CHECK (
        debut_creneau_jour > 0
        AND fin_creneau_jour > 0
        AND debut_creneau_heure >= 0 AND debut_creneau_heure <= 23
        AND fin_creneau_heure >= 0 AND fin_creneau_heure <= 23
    )
);

-- Table de jointure entre Utilisateur et Creneau
CREATE TABLE UtilisateurCreneau (
    id_utilisateur INT REFERENCES Utilisateur(id_utilisateur) ON DELETE CASCADE,
    id_creneau INT REFERENCES CreneauConnexion(id_creneau) ON DELETE CASCADE,
    PRIMARY KEY (id_utilisateur, id_creneau)
);

-- File d'attente pour les réservations pour la régulation des flux

CREATE TABLE FileAttente (
    id_file SERIAL PRIMARY KEY,
    id_even INT NOT NULL REFERENCES Evenement(id_even) ON DELETE CASCADE,
    id_utilisateur INT NOT NULL REFERENCES Utilisateur(id_utilisateur) ON DELETE CASCADE,
    numero_place_file INT NOT NULL,
    date_inscription_file_jour INT NOT NULL DEFAULT current_jour(),
    date_inscription_file_heure INT NOT NULL DEFAULT current_heure(),
    CONSTRAINT chk_numero_place_file CHECK (numero_place_file > 0),
    CONSTRAINT chk_unique_file UNIQUE (id_even, id_utilisateur),
    CONSTRAINT chk_date_inscription_file CHECK (
        (date_inscription_file_jour < current_jour())
        OR (date_inscription_file_jour = current_jour() AND date_inscription_file_heure <= current_heure())
    ),
    CONSTRAINT chk_file_jh_range CHECK (
        date_inscription_file_jour > 0
        AND date_inscription_file_heure >= 0 AND date_inscription_file_heure <= 23
    )
);

-- Règles de réservation
CREATE TABLE RegleResa (
    id_regle SERIAL PRIMARY KEY,
    libelle VARCHAR(255) NOT NULL,
    description_regle TEXT
);

-- Table de jointure entre Règles de réservation et Statuts 
CREATE TABLE RegleResaStatut (
    id_regle INT NOT NULL REFERENCES RegleResa(id_regle) ON DELETE CASCADE,
    nom_statut VARCHAR(50) NOT NULL REFERENCES Statut(nom_statut) ON DELETE CASCADE,
    PRIMARY KEY (id_regle, nom_statut)
);

-- Table de jointure entre Règles de réservation et Phases
CREATE TABLE RegleResaEvenement (
    id_regle INT NOT NULL REFERENCES RegleResa(id_regle) ON DELETE CASCADE,
    id_even INT NOT NULL REFERENCES Evenement(id_even) ON DELETE CASCADE,
    PRIMARY KEY (id_regle, id_even)
);

-- Règles de quota pour réguler le nombre de places réservées
CREATE TABLE RegleQuota (
    id_regle INT NOT NULL PRIMARY KEY REFERENCES RegleResa(id_regle) ON DELETE CASCADE,
    nb_max_places_par_utilisateur INT NOT NULL,
    nb_max_places_totales INT NOT NULL,
    CONSTRAINT chk_nb_max_places CHECK (nb_max_places_par_utilisateur > 0 AND nb_max_places_totales > 0)
);

-- Règles tarifaires
CREATE TABLE RegleTarif (
    id_regle INT NOT NULL PRIMARY KEY REFERENCES RegleResa(id_regle) ON DELETE CASCADE,
    seuil_minimum INT NOT NULL,
    pourcentage_reduction DECIMAL(5, 2) NOT NULL,
    date_expiration_jour INT NOT NULL,
    date_expiration_heure INT NOT NULL,
    CONSTRAINT chk_seuil_minimum CHECK (seuil_minimum > 0),
    CONSTRAINT chk_pourcentage_reduction CHECK (pourcentage_reduction >= 0 AND pourcentage_reduction <= 100),
    CONSTRAINT chk_date_expiration CHECK (
        (date_expiration_jour > current_jour())
        OR (date_expiration_jour = current_jour() AND date_expiration_heure > current_heure())
    ),
    CONSTRAINT chk_tarif_jh_range CHECK (
        date_expiration_jour > 0
        AND date_expiration_heure >= 0 AND date_expiration_heure <= 23
    )
);

-- Règles d'annulation
CREATE TABLE RegleAnnulation (
    id_regle INT NOT NULL PRIMARY KEY REFERENCES RegleResa(id_regle) ON DELETE CASCADE,
    delai_annulation_jour INT NOT NULL,
    delai_annulation_heure INT NOT NULL,
    penalite_annulation DECIMAL(5, 2) NOT NULL,
    type_annulation type_annulation_enum NOT NULL,
    CONSTRAINT chk_penalite_annulation CHECK (penalite_annulation >= 0 AND penalite_annulation <= 100),
    CONSTRAINT chk_delai_annulation CHECK (
        (delai_annulation_jour > current_jour())
        OR (delai_annulation_jour = current_jour() AND delai_annulation_heure > current_heure())
    ),
    CONSTRAINT chk_annulation_jh_range CHECK (
        delai_annulation_jour > 0
        AND delai_annulation_heure >= 0 AND delai_annulation_heure <= 23
    )
);

-- Règles d'échange de billets
CREATE TABLE RegleEchange (
    id_regle INT NOT NULL PRIMARY KEY REFERENCES RegleResa(id_regle) ON DELETE CASCADE,
    plafond_revente DECIMAL(10, 2) NOT NULL,
    delai_revente_jour INT NOT NULL,
    delai_revente_heure INT NOT NULL,
    CONSTRAINT chk_plafond_revente CHECK (plafond_revente > 0),
    CONSTRAINT chk_delai_revente CHECK (
        (delai_revente_jour > current_jour())
        OR (delai_revente_jour = current_jour() AND delai_revente_heure > current_heure())
    ),
    CONSTRAINT chk_echange_jh_range CHECK (
        delai_revente_jour > 0
        AND delai_revente_heure >= 0 AND delai_revente_heure <= 23
    )
);

-- Table TEMPS pour le contrôle du temps
CREATE TABLE TEMPS (
    jour INTEGER NOT NULL,
    heure INTEGER NOT NULL CHECK (heure >= 0 AND heure < 24)
);

-- Indexes

-- 1. Pour toutes les manipulations sur les billets (capacités, conflits, annulations, quotas…)
CREATE INDEX idx_billet_evenement ON Billet(id_even);
CREATE INDEX idx_billet_reservation ON Billet(id_resa);

-- 2. Pour l’assignation de créneaux et l'équilibrage
CREATE INDEX idx_creneau_evenement ON CreneauConnexion(id_even);
CREATE INDEX idx_util_creneau_creneau ON UtilisateurCreneau(id_creneau);

-- 3. Pour la file d’attente (mise à jour & vérifications de place)
CREATE INDEX idx_file_evenement ON FileAttente(id_even);
CREATE INDEX idx_file_utilisateur ON FileAttente(id_utilisateur);

-- 4. Pour l’application des règles de quota / tarif
CREATE INDEX idx_regle_evenement ON RegleResaEvenement(id_even);
CREATE INDEX idx_regle_statut ON RegleResaStatut(nom_statut);