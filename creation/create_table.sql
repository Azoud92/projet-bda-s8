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
    date_inscription TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    points_rewards INT NOT NULL DEFAULT 0,
    CONSTRAINT chk_points_rewards CHECK (points_rewards >= 0),
    CONSTRAINT chk_email_format CHECK (email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$')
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
    debut_acquisition TIMESTAMP NOT NULL,
    fin_acquisition TIMESTAMP NOT NULL,
    PRIMARY KEY (id_utilisateur, nom_statut),
    CONSTRAINT chk_dates_valides CHECK (debut_acquisition < fin_acquisition)
);

-- Réservations d'événements
CREATE TABLE Reservation (
    id_resa SERIAL PRIMARY KEY,
    id_utilisateur INT NOT NULL REFERENCES Utilisateur(id_utilisateur) ON DELETE CASCADE,
    date_resa TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    mode_paiement mode_paiement_enum NOT NULL,
    date_confirmation TIMESTAMP,
    code_promo VARCHAR(50),
    CONSTRAINT chk_confirmation_date CHECK (date_confirmation IS NULL OR date_confirmation > date_resa)
);

-- Événements
CREATE TABLE Evenement (
    id_even SERIAL PRIMARY KEY,
    id_even_parent INT REFERENCES Evenement(id_even) ON DELETE CASCADE,
    nom_even VARCHAR(100) NOT NULL,
    debut_even TIMESTAMP NOT NULL,
    fin_even TIMESTAMP NOT NULL,
    lieu VARCHAR(100) NOT NULL,
    capacite_max INT NOT NULL,
    CONSTRAINT chk_even_parent CHECK (id_even_parent IS NULL OR id_even_parent <> id_even),
    CONSTRAINT chk_dates_valides CHECK (debut_even < fin_even),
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
    debut_creneau TIMESTAMP NOT NULL,
    fin_creneau TIMESTAMP NOT NULL,
    phase VARCHAR(50) NOT NULL REFERENCES Phase(nom_phase) ON DELETE CASCADE,
    CONSTRAINT chk_dates_valides CHECK (debut_creneau < fin_creneau)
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
    date_inscription_file TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_numero_place_file CHECK (numero_place_file > 0),
    CONSTRAINT chk_date_inscription_file CHECK (date_inscription_file <= CURRENT_TIMESTAMP),
    CONSTRAINT chk_unique_file UNIQUE (id_even, id_utilisateur)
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
    date_expiration TIMESTAMP NOT NULL,
    CONSTRAINT chk_seuil_minimum CHECK (seuil_minimum > 0),
    CONSTRAINT chk_pourcentage_reduction CHECK (pourcentage_reduction >= 0 AND pourcentage_reduction <= 100),
    CONSTRAINT chk_date_expiration CHECK (date_expiration > CURRENT_TIMESTAMP)
);

-- Règles d'annulation
CREATE TABLE RegleAnnulation (
    id_regle INT NOT NULL PRIMARY KEY REFERENCES RegleResa(id_regle) ON DELETE CASCADE,
    delai_annulation TIMESTAMP NOT NULL,
    penalite_annulation DECIMAL(5, 2) NOT NULL,
    type_annulation type_annulation_enum NOT NULL,
    CONSTRAINT chk_delai_annulation CHECK (delai_annulation > CURRENT_TIMESTAMP),
    CONSTRAINT chk_penalite_annulation CHECK (penalite_annulation >= 0 AND penalite_annulation <= 100)
);

-- Règles d'échange de billets
CREATE TABLE RegleEchange (
    id_regle INT NOT NULL PRIMARY KEY REFERENCES RegleResa(id_regle) ON DELETE CASCADE,
    plafond_revente DECIMAL(10, 2) NOT NULL,
    delai_revente TIMESTAMP NOT NULL,
    CONSTRAINT chk_plafond_revente CHECK (plafond_revente > 0),
    CONSTRAINT chk_delai_revente CHECK (delai_revente > CURRENT_TIMESTAMP)
);

-- Table TEMPS pour le contrôle du temps
CREATE TABLE TEMPS (
    jour INTEGER NOT NULL,
    heure INTEGER NOT NULL CHECK (heure >= 0 AND heure < 24)
);