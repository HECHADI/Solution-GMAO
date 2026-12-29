-- GMAO : reconstruction complète de la base (à importer dans phpMyAdmin, onglet Importer)
DROP DATABASE IF EXISTS gmao;
CREATE DATABASE gmao CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;


-- ===== 1f7babd6-1783773615573_gmao_structure.sql =====
USE gmao;
-- ============================================================
--  GMAO - Script de création de la base de données
--  Compatible : MySQL 5.7+ / MariaDB (XAMPP v3.3.0)
--  Encodage   : UTF-8
-- ============================================================

-- Création et sélection de la base de données
CREATE DATABASE IF NOT EXISTS gmao
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE gmao;

-- ============================================================
-- Désactivation temporaire des contraintes FK pendant la création
-- ============================================================
SET FOREIGN_KEY_CHECKS = 0;

-- ============================================================
-- Table : Utilisateur
-- ============================================================
CREATE TABLE IF NOT EXISTS Utilisateur (
    id            INT             NOT NULL AUTO_INCREMENT,
    nom           VARCHAR(100)    NOT NULL,
    email         VARCHAR(150)    NOT NULL,
    mot_de_passe  VARCHAR(255)    NOT NULL,   -- Stocker un hash (bcrypt, argon2…)
    role          ENUM('MANAGER','TECHNICIEN') NOT NULL DEFAULT 'TECHNICIEN',
    actif         TINYINT(1)      NOT NULL DEFAULT 1,
    created_at    DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_utilisateur   PRIMARY KEY (id),
    CONSTRAINT uq_utilisateur_email UNIQUE (email)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Comptes utilisateurs de l''application GMAO';

-- ============================================================
-- Table : Client
-- ============================================================
CREATE TABLE IF NOT EXISTS Client (
    id            INT             NOT NULL AUTO_INCREMENT,
    nom           VARCHAR(150)    NOT NULL,
    adresse       TEXT,
    telephone     VARCHAR(20),
    email         VARCHAR(150),
    created_at    DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_client        PRIMARY KEY (id),
    CONSTRAINT uq_client_email  UNIQUE (email)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Clients de l''entreprise';

-- ============================================================
-- Table : Site
-- ============================================================
CREATE TABLE IF NOT EXISTS Site (
    id                  INT             NOT NULL AUTO_INCREMENT,
    nom                 VARCHAR(150)    NOT NULL,
    adresse             TEXT,
    coordonnees_gps     VARCHAR(50),    -- Format : "latitude,longitude" ex: "48.8566,2.3522"
    client_id           INT             NOT NULL,
    created_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_site          PRIMARY KEY (id),
    CONSTRAINT fk_site_client   FOREIGN KEY (client_id)
                                REFERENCES Client(id)
                                ON UPDATE CASCADE
                                ON DELETE RESTRICT
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Sites géographiques appartenant aux clients';

-- Index sur la clé étrangère
CREATE INDEX idx_site_client_id ON Site (client_id);

-- ============================================================
-- Table : Equipement
-- ============================================================
CREATE TABLE IF NOT EXISTS Equipement (
    id                  INT             NOT NULL AUTO_INCREMENT,
    nom                 VARCHAR(150)    NOT NULL,
    categorie           VARCHAR(100),
    marque              VARCHAR(100),
    modele              VARCHAR(100),
    numero_serie        VARCHAR(100),
    date_installation   DATE,
    statut              ENUM('EN_SERVICE','EN_PANNE','EN_MAINTENANCE','HORS_SERVICE','RETIRE')
                                        NOT NULL DEFAULT 'EN_SERVICE',
    site_id             INT             NOT NULL,
    created_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_equipement            PRIMARY KEY (id),
    CONSTRAINT uq_equipement_serie      UNIQUE (numero_serie),
    CONSTRAINT fk_equipement_site       FOREIGN KEY (site_id)
                                        REFERENCES Site(id)
                                        ON UPDATE CASCADE
                                        ON DELETE RESTRICT
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Équipements installés sur les sites clients';

-- Index sur la clé étrangère et le statut (requêtes fréquentes)
CREATE INDEX idx_equipement_site_id ON Equipement (site_id);
CREATE INDEX idx_equipement_statut  ON Equipement (statut);

-- ============================================================
-- Réactivation des contraintes FK
-- ============================================================
SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- Données de test (optionnel — commenter si non nécessaire)
-- ============================================================

-- Utilisateurs
INSERT INTO Utilisateur (nom, email, mot_de_passe, role) VALUES
    ('Alice Martin',  'alice@gmao.fr',  '$2y$10$EXEMPLE_HASH_BCRYPT_ICI_1', 'MANAGER'),
    ('Bob Dupont',    'bob@gmao.fr',    '$2y$10$EXEMPLE_HASH_BCRYPT_ICI_2', 'TECHNICIEN'),
    ('Clara Morin',   'clara@gmao.fr',  '$2y$10$EXEMPLE_HASH_BCRYPT_ICI_3', 'TECHNICIEN');

-- Clients
INSERT INTO Client (nom, adresse, telephone, email) VALUES
    ('Industrie Alpha', '12 rue de la Forge, 75001 Paris', '0123456789', 'contact@alpha.fr'),
    ('Bêta Services',   '45 avenue du Parc, 69002 Lyon',   '0456789012', 'info@beta.fr');

-- Sites
INSERT INTO Site (nom, adresse, coordonnees_gps, client_id) VALUES
    ('Usine Paris Nord',    '12 rue de la Forge, 75001 Paris', '48.8566,2.3522', 1),
    ('Entrepôt Lyon Sud',   '45 avenue du Parc, 69002 Lyon',   '45.7640,4.8357', 2),
    ('Atelier Lyon Est',    '8 rue des Acacias, 69003 Lyon',    '45.7590,4.8520', 2);

-- Équipements
INSERT INTO Equipement (nom, categorie, marque, modele, numero_serie, date_installation, statut, site_id) VALUES
    ('Compresseur A1',   'Pneumatique', 'Atlas Copco', 'GA15',   'SN-2024-001', '2024-01-15', 'EN_SERVICE',     1),
    ('Pompe Hydraulique','Hydraulique',  'Grundfos',   'CM3-5',  'SN-2023-042', '2023-06-10', 'EN_MAINTENANCE', 1),
    ('CVC Bâtiment B',   'Climatisation','Daikin',     'VRV-IV', 'SN-2022-118', '2022-11-20', 'EN_SERVICE',     2),
    ('Groupe Électrogène','Électrique',  'Kohler',     'KD20',   'SN-2021-007', '2021-03-05', 'EN_PANNE',       3);

-- ============================================================
-- Fin du script
-- ============================================================


-- ===== 5bc6a8b8-1783773615576_gmao_patch_intervention.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Ajout de la table Intervention
--  À exécuter après le script gmao_structure.sql initial
-- ============================================================

USE gmao;

SET FOREIGN_KEY_CHECKS = 0;

-- ============================================================
-- Table : Intervention
-- ============================================================
CREATE TABLE IF NOT EXISTS Intervention (
    id              INT             NOT NULL AUTO_INCREMENT,
    titre           VARCHAR(200)    NOT NULL,
    description     TEXT,
    type            ENUM('PREVENTIF','CURATIF')              NOT NULL,
    statut          ENUM('A_FAIRE','EN_COURS','REALISE')     NOT NULL DEFAULT 'A_FAIRE',
    date_debut      DATETIME,
    date_fin        DATETIME,
    duree_estimee   INT,                                   -- en minutes
    equipement_id   INT             NOT NULL,
    technicien_id   INT,                                   -- NULL = non assignée
    created_at      DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_intervention                  PRIMARY KEY (id),
    CONSTRAINT fk_intervention_equipement       FOREIGN KEY (equipement_id)
                                                REFERENCES Equipement(id)
                                                ON UPDATE CASCADE
                                                ON DELETE RESTRICT,
    CONSTRAINT fk_intervention_technicien       FOREIGN KEY (technicien_id)
                                                REFERENCES Utilisateur(id)
                                                ON UPDATE CASCADE
                                                ON DELETE SET NULL,
    CONSTRAINT chk_intervention_dates           CHECK (date_fin IS NULL OR date_debut IS NULL OR date_debut < date_fin),
    CONSTRAINT chk_intervention_duree           CHECK (duree_estimee IS NULL OR duree_estimee > 0)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Interventions de maintenance sur les équipements';

-- Index de performance
CREATE INDEX idx_intervention_equipement_id ON Intervention (equipement_id);
CREATE INDEX idx_intervention_technicien_id ON Intervention (technicien_id);
CREATE INDEX idx_intervention_statut        ON Intervention (statut);

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- Données de test
-- ============================================================
INSERT INTO Intervention (titre, description, type, statut, date_debut, duree_estimee, equipement_id, technicien_id)
VALUES
    ('Vérification filtre compresseur',
     'Contrôle et remplacement du filtre à air du compresseur A1',
     'PREVENTIF', 'EN_COURS',
     '2026-07-08 09:00:00', 60, 1, 2),

    ('Réparation pompe hydraulique',
     'Diagnostic et réparation de la panne de la pompe hydraulique',
     'CURATIF', 'A_FAIRE',
     NULL, 120, 2, NULL),

    ('Maintenance CVC annuelle',
     'Nettoyage et contrôle complet du système CVC',
     'PREVENTIF', 'A_FAIRE',
     '2026-07-15 08:00:00', 180, 3, 3);


-- ===== c8201d0f-1783773615578_gmao_patch_routing.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Ajout des champs de routage à Intervention
--  À exécuter après gmao_patch_intervention.sql
-- ============================================================

USE gmao;

ALTER TABLE Intervention
    ADD COLUMN distance_km INT DEFAULT NULL COMMENT 'Distance estimée depuis l''intervention précédente (km)',
    ADD COLUMN temps_trajet_minutes INT DEFAULT NULL COMMENT 'Temps de trajet estimé (minutes)';

-- ============================================================
-- Fin du script
-- ============================================================


-- ===== e1e456f8-1783773615579_gmao_patch_stock.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Ajout de la gestion des stocks
-- ============================================================

USE gmao;

-- 1. Catalogue des pièces détachées
CREATE TABLE PieceDetachee (
    id INT AUTO_INCREMENT PRIMARY KEY,
    reference VARCHAR(100) NOT NULL UNIQUE,
    nom VARCHAR(255) NOT NULL,
    prix_unitaire DECIMAL(10,2) DEFAULT 0.00
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Stock embarqué par technicien (Véhicule)
CREATE TABLE StockVehicule (
    id INT AUTO_INCREMENT PRIMARY KEY,
    technicien_id INT NOT NULL,
    piece_id INT NOT NULL,
    quantite INT NOT NULL DEFAULT 0,
    CONSTRAINT fk_stock_tech FOREIGN KEY (technicien_id) REFERENCES Utilisateur(id) ON DELETE CASCADE,
    CONSTRAINT fk_stock_piece FOREIGN KEY (piece_id) REFERENCES PieceDetachee(id) ON DELETE CASCADE,
    UNIQUE KEY uk_tech_piece (technicien_id, piece_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Pièces utilisées lors d'une intervention
CREATE TABLE PieceUtilisee (
    id INT AUTO_INCREMENT PRIMARY KEY,
    intervention_id INT NOT NULL,
    piece_id INT NOT NULL,
    quantite INT NOT NULL,
    CONSTRAINT fk_utilisee_interv FOREIGN KEY (intervention_id) REFERENCES Intervention(id) ON DELETE CASCADE,
    CONSTRAINT fk_utilisee_piece FOREIGN KEY (piece_id) REFERENCES PieceDetachee(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- Insertion de données de test
-- ============================================================
INSERT INTO PieceDetachee (reference, nom, prix_unitaire) VALUES
('FIL-001', 'Filtre à air industriel', 45.50),
('POM-120', 'Pompe de relevage 120W', 250.00),
('JNT-O-50', 'Joint torique 50mm', 2.00);

-- On suppose que le technicien avec ID 2 existe (selon le script initial)
INSERT INTO StockVehicule (technicien_id, piece_id, quantite) VALUES
(2, 1, 5),  -- 5 Filtres
(2, 2, 1),  -- 1 Pompe
(2, 3, 20); -- 20 Joints


-- ===== gmao_patch_plan_maintenance.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Ajout de la gestion des Plans de Maintenance
--  Préventive récurrente (remplace le calcul d'échéance simulé
--  côté front par une vraie fréquence stockée en base)
--  À exécuter après gmao_patch_stock.sql
-- ============================================================

USE gmao;

SET FOREIGN_KEY_CHECKS = 0;

-- ============================================================
-- Table : PlanMaintenance
-- ============================================================
CREATE TABLE IF NOT EXISTS PlanMaintenance (
    id                   INT             NOT NULL AUTO_INCREMENT,
    nom                  VARCHAR(200)    NOT NULL,
    description          TEXT,
    equipement_id        INT             NOT NULL,
    frequence_valeur     INT             NOT NULL,
    frequence_unite      ENUM('JOUR','SEMAINE','MOIS','ANNEE') NOT NULL DEFAULT 'MOIS',
    duree_estimee        INT,                                   -- en minutes
    type_reglementaire   VARCHAR(150),                          -- ex: "Vérification électrique périodique"
    delai_alerte_jours   INT             NOT NULL DEFAULT 15,   -- anticipation avant échéance pour générer l'OT
    derniere_execution   DATE,
    prochaine_echeance   DATE,
    actif                TINYINT(1)      NOT NULL DEFAULT 1,
    created_at           DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_plan_maintenance         PRIMARY KEY (id),
    CONSTRAINT fk_plan_equipement          FOREIGN KEY (equipement_id)
                                            REFERENCES Equipement(id)
                                            ON UPDATE CASCADE
                                            ON DELETE CASCADE,
    CONSTRAINT chk_plan_frequence_valeur   CHECK (frequence_valeur > 0),
    CONSTRAINT chk_plan_delai_alerte       CHECK (delai_alerte_jours >= 0)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Plans de maintenance préventive récurrente par équipement';

CREATE INDEX idx_plan_equipement_id     ON PlanMaintenance (equipement_id);
CREATE INDEX idx_plan_actif             ON PlanMaintenance (actif);
CREATE INDEX idx_plan_prochaine_echeance ON PlanMaintenance (prochaine_echeance);

-- ============================================================
-- Lien Intervention → PlanMaintenance (traçabilité + calcul auto)
-- ============================================================
ALTER TABLE Intervention
    ADD COLUMN plan_maintenance_id INT DEFAULT NULL COMMENT 'Plan de maintenance à l''origine de cette intervention (NULL si créée manuellement)',
    ADD CONSTRAINT fk_intervention_plan FOREIGN KEY (plan_maintenance_id)
        REFERENCES PlanMaintenance(id)
        ON UPDATE CASCADE
        ON DELETE SET NULL;

CREATE INDEX idx_intervention_plan_id ON Intervention (plan_maintenance_id);

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- Données de test
-- ============================================================
INSERT INTO PlanMaintenance
    (nom, description, equipement_id, frequence_valeur, frequence_unite, duree_estimee, type_reglementaire, delai_alerte_jours, derniere_execution, prochaine_echeance)
VALUES
    ('Vérification filtre compresseur A1',
     'Contrôle et remplacement du filtre à air du compresseur',
     1, 3, 'MOIS', 60, NULL, 15,
     '2026-04-08', '2026-07-08'),

    ('Maintenance CVC annuelle',
     'Nettoyage et contrôle complet du système CVC',
     3, 1, 'ANNEE', 180, 'Contrôle réglementaire climatisation',
     15, '2025-07-15', '2026-07-15'),

    ('Vérification électrique groupe électrogène',
     'Contrôle périodique de sécurité électrique',
     4, 6, 'MOIS', 90, 'Vérification électrique périodique',
     15, NULL, NULL);

-- ============================================================
-- Fin du script
-- ============================================================


-- ===== gmao_patch_stock_mouvements.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Seuil d'alerte + historique des mouvements
--  de stock (remplace le seuil hardcodé "<=1" du front mocké)
--  À exécuter après gmao_patch_stock.sql
-- ============================================================

USE gmao;

SET FOREIGN_KEY_CHECKS = 0;

-- ============================================================
-- 1. Seuil d'alerte par pièce (chaque référence a sa propre criticité)
-- ============================================================
ALTER TABLE PieceDetachee
    ADD COLUMN seuil_alerte INT NOT NULL DEFAULT 5
        COMMENT 'Quantité (par véhicule) en dessous de laquelle le stock est considéré critique';

-- Ajustement des données de test avec des seuils cohérents
UPDATE PieceDetachee SET seuil_alerte = 3  WHERE reference = 'FIL-001';
UPDATE PieceDetachee SET seuil_alerte = 1  WHERE reference = 'POM-120';
UPDATE PieceDetachee SET seuil_alerte = 10 WHERE reference = 'JNT-O-50';

-- ============================================================
-- 2. Historique des mouvements de stock
-- ============================================================
CREATE TABLE IF NOT EXISTS MouvementStock (
    id                      INT             NOT NULL AUTO_INCREMENT,
    technicien_id           INT             NOT NULL,   -- véhicule concerné par le mouvement
    piece_id                INT             NOT NULL,
    type_mouvement          ENUM('APPROVISIONNEMENT','CONSOMMATION','TRANSFERT_ENTRANT','TRANSFERT_SORTANT','AJUSTEMENT')
                                            NOT NULL,
    quantite                INT             NOT NULL,   -- toujours positif ; le type indique le sens
    technicien_source_id    INT             DEFAULT NULL, -- renseigné pour TRANSFERT_ENTRANT : d'où vient la pièce
    intervention_id         INT             DEFAULT NULL, -- renseigné pour CONSOMMATION : quelle intervention
    utilisateur_id          INT             DEFAULT NULL, -- qui a déclenché le mouvement (ex: manager réapprovisionnant)
    commentaire             VARCHAR(255),
    created_at              DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_mouvement_stock              PRIMARY KEY (id),
    CONSTRAINT fk_mouvement_technicien          FOREIGN KEY (technicien_id)
                                                REFERENCES Utilisateur(id)
                                                ON DELETE CASCADE,
    CONSTRAINT fk_mouvement_piece               FOREIGN KEY (piece_id)
                                                REFERENCES PieceDetachee(id)
                                                ON DELETE CASCADE,
    CONSTRAINT fk_mouvement_technicien_source    FOREIGN KEY (technicien_source_id)
                                                REFERENCES Utilisateur(id)
                                                ON DELETE SET NULL,
    CONSTRAINT fk_mouvement_intervention         FOREIGN KEY (intervention_id)
                                                REFERENCES Intervention(id)
                                                ON DELETE SET NULL,
    CONSTRAINT fk_mouvement_utilisateur          FOREIGN KEY (utilisateur_id)
                                                REFERENCES Utilisateur(id)
                                                ON DELETE SET NULL,
    CONSTRAINT chk_mouvement_quantite            CHECK (quantite > 0)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Historique de tous les mouvements de stock embarqué (traçabilité)';

CREATE INDEX idx_mouvement_technicien_id ON MouvementStock (technicien_id);
CREATE INDEX idx_mouvement_piece_id      ON MouvementStock (piece_id);
CREATE INDEX idx_mouvement_type          ON MouvementStock (type_mouvement);
CREATE INDEX idx_mouvement_created_at    ON MouvementStock (created_at);

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- Données de test (historique initial cohérent avec StockVehicule existant)
-- ============================================================
INSERT INTO MouvementStock (technicien_id, piece_id, type_mouvement, quantite, utilisateur_id, commentaire) VALUES
    (2, 1, 'APPROVISIONNEMENT', 5,  1, 'Approvisionnement initial'),
    (2, 2, 'APPROVISIONNEMENT', 1,  1, 'Approvisionnement initial'),
    (2, 3, 'APPROVISIONNEMENT', 20, 1, 'Approvisionnement initial');

-- ============================================================
-- Fin du script
-- ============================================================


-- ===== gmao_patch_chantier.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Ajout de la gestion des Chantiers / Projets
--  Regroupe plusieurs interventions sous un même projet complexe
--  À exécuter après gmao_patch_routing.sql
-- ============================================================

USE gmao;

SET FOREIGN_KEY_CHECKS = 0;

-- ============================================================
-- Table : Chantier
-- ============================================================
CREATE TABLE IF NOT EXISTS Chantier (
    id                   INT             NOT NULL AUTO_INCREMENT,
    nom                  VARCHAR(200)    NOT NULL,
    description          TEXT,
    site_id              INT             NOT NULL,
    responsable_id       INT             DEFAULT NULL,   -- manager référent du projet
    date_debut_prevue    DATE,
    date_fin_prevue      DATE,
    statut               ENUM('PLANIFIE','EN_COURS','TERMINE','ANNULE') NOT NULL DEFAULT 'PLANIFIE',
    budget_estime        DECIMAL(10,2)   DEFAULT NULL,
    created_at           DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at           DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_chantier                  PRIMARY KEY (id),
    CONSTRAINT fk_chantier_site              FOREIGN KEY (site_id)
                                             REFERENCES Site(id)
                                             ON UPDATE CASCADE
                                             ON DELETE RESTRICT,
    CONSTRAINT fk_chantier_responsable        FOREIGN KEY (responsable_id)
                                             REFERENCES Utilisateur(id)
                                             ON UPDATE CASCADE
                                             ON DELETE SET NULL,
    CONSTRAINT chk_chantier_dates            CHECK (date_fin_prevue IS NULL OR date_debut_prevue IS NULL OR date_debut_prevue <= date_fin_prevue),
    CONSTRAINT chk_chantier_budget           CHECK (budget_estime IS NULL OR budget_estime >= 0)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Chantiers / projets regroupant plusieurs interventions';

CREATE INDEX idx_chantier_site_id     ON Chantier (site_id);
CREATE INDEX idx_chantier_statut      ON Chantier (statut);
CREATE INDEX idx_chantier_responsable ON Chantier (responsable_id);

-- ============================================================
-- Lien Intervention → Chantier (une intervention peut appartenir
-- à un projet, ou rester isolée si chantier_id est NULL)
-- ============================================================
ALTER TABLE Intervention
    ADD COLUMN chantier_id INT DEFAULT NULL COMMENT 'Chantier/projet auquel appartient cette intervention (NULL si isolée)',
    ADD CONSTRAINT fk_intervention_chantier FOREIGN KEY (chantier_id)
        REFERENCES Chantier(id)
        ON UPDATE CASCADE
        ON DELETE SET NULL;

CREATE INDEX idx_intervention_chantier_id ON Intervention (chantier_id);

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- Données de test (reprend les deux projets du mock React)
-- ============================================================
INSERT INTO Chantier (nom, description, site_id, responsable_id, date_debut_prevue, statut, budget_estime) VALUES
    ('🏗️ Rénovation complète de l''usine Nord',
     'Remplacement des compresseurs et mise aux normes électriques',
     1, 1, '2026-06-01', 'EN_COURS', 15000.00),

    ('💡 Audit Énergétique & Éclairage',
     'Recensement des points lumineux et pose de capteurs de consommation',
     2, 1, '2026-07-01', 'EN_COURS', 4500.00);

-- Rattachement des interventions de test existantes aux chantiers (exemples)
UPDATE Intervention SET chantier_id = 1 WHERE id IN (1, 2);
UPDATE Intervention SET chantier_id = 2 WHERE id = 3;

-- ============================================================
-- Fin du script
-- ============================================================


-- ===== gmao_patch_facturation.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Facturation
--  - Taux horaire (paramètre global + surcharge par technicien)
--  - Table Facture (persistée, numérotée, avec statut)
--  - Table LigneFacturePiece (prix figé au moment de la facturation,
--    indépendant d'une évolution ultérieure de PieceDetachee.prix_unitaire)
--  À exécuter après gmao_patch_chantier.sql
-- ============================================================

USE gmao;

SET FOREIGN_KEY_CHECKS = 0;

-- ============================================================
-- 1. Taux horaire par technicien (surcharge optionnelle)
-- ============================================================
ALTER TABLE Utilisateur
    ADD COLUMN taux_horaire DECIMAL(10,2) DEFAULT NULL
        COMMENT 'Taux horaire personnalisé de ce technicien ; NULL = utilise le taux par défaut global';

-- ============================================================
-- 2. Paramètre global (table à une seule ligne, id=1 forcé)
-- ============================================================
CREATE TABLE IF NOT EXISTS ParametreFacturation (
    id                    INT             NOT NULL DEFAULT 1,
    taux_horaire_defaut   DECIMAL(10,2)   NOT NULL DEFAULT 50.00,
    updated_at            DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_parametre_facturation PRIMARY KEY (id),
    CONSTRAINT chk_parametre_singleton  CHECK (id = 1),
    CONSTRAINT chk_taux_horaire_defaut  CHECK (taux_horaire_defaut > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
  COMMENT='Paramètres globaux de facturation (une seule ligne)';

INSERT INTO ParametreFacturation (id, taux_horaire_defaut) VALUES (1, 50.00);

-- ============================================================
-- 3. Facture
-- ============================================================
CREATE TABLE IF NOT EXISTS Facture (
    id                       INT             NOT NULL AUTO_INCREMENT,
    numero                   VARCHAR(30)     NOT NULL,
    client_id                INT             NOT NULL,
    chantier_id              INT             DEFAULT NULL,
    intervention_id          INT             DEFAULT NULL,
    statut                   ENUM('BROUILLON','ENVOYEE','PAYEE','EN_RETARD','ANNULEE')
                                             NOT NULL DEFAULT 'BROUILLON',
    date_emission            DATE            NOT NULL,
    date_echeance            DATE,
    heures_main_oeuvre       DECIMAL(6,2)    NOT NULL DEFAULT 0,
    taux_horaire_applique    DECIMAL(10,2)   NOT NULL,
    montant_main_oeuvre      DECIMAL(10,2)   NOT NULL DEFAULT 0,
    montant_pieces           DECIMAL(10,2)   NOT NULL DEFAULT 0,
    montant_total            DECIMAL(10,2)   NOT NULL DEFAULT 0,
    created_at               DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at               DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_facture                PRIMARY KEY (id),
    CONSTRAINT uq_facture_numero         UNIQUE (numero),
    CONSTRAINT fk_facture_client          FOREIGN KEY (client_id)
                                          REFERENCES Client(id)
                                          ON DELETE RESTRICT,
    CONSTRAINT fk_facture_chantier        FOREIGN KEY (chantier_id)
                                          REFERENCES Chantier(id)
                                          ON DELETE SET NULL,
    CONSTRAINT fk_facture_intervention    FOREIGN KEY (intervention_id)
                                          REFERENCES Intervention(id)
                                          ON DELETE SET NULL,
    -- Une facture couvre SOIT un chantier entier, SOIT une intervention isolée, jamais les deux
    CONSTRAINT chk_facture_origine        CHECK (
                                              (intervention_id IS NOT NULL AND chantier_id IS NULL)
                                              OR (intervention_id IS NULL AND chantier_id IS NOT NULL)
                                          )
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Factures clients, générées depuis une intervention isolée ou un chantier complet';

CREATE INDEX idx_facture_client_id     ON Facture (client_id);
CREATE INDEX idx_facture_statut        ON Facture (statut);
CREATE INDEX idx_facture_date_emission ON Facture (date_emission);

-- ============================================================
-- 4. Lignes de pièces facturées (prix figé au moment de l'émission)
-- ============================================================
CREATE TABLE IF NOT EXISTS LigneFacturePiece (
    id                       INT             NOT NULL AUTO_INCREMENT,
    facture_id               INT             NOT NULL,
    piece_id                 INT             DEFAULT NULL,   -- conservé pour référence ; NULL si la pièce catalogue est supprimée depuis
    piece_nom_snapshot       VARCHAR(255)    NOT NULL,        -- figé : le nom au moment de la facturation
    quantite                 INT             NOT NULL,
    prix_unitaire_snapshot   DECIMAL(10,2)   NOT NULL,        -- figé : indépendant d'une évolution ultérieure du prix catalogue
    montant_ligne            DECIMAL(10,2)   NOT NULL,

    CONSTRAINT pk_ligne_facture_piece   PRIMARY KEY (id),
    CONSTRAINT fk_ligne_facture          FOREIGN KEY (facture_id)
                                         REFERENCES Facture(id)
                                         ON DELETE CASCADE,
    CONSTRAINT fk_ligne_piece            FOREIGN KEY (piece_id)
                                         REFERENCES PieceDetachee(id)
                                         ON DELETE SET NULL,
    CONSTRAINT chk_ligne_quantite        CHECK (quantite > 0)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Lignes de pièces facturées, prix figé indépendamment du catalogue';

CREATE INDEX idx_ligne_facture_id ON LigneFacturePiece (facture_id);

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- Fin du script (pas de données de test : les factures doivent être
-- générées via l'API à partir d'interventions/chantiers réels)
-- ============================================================


-- ===== gmao_patch_auth.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Authentification (tokens de réinitialisation
--  de mot de passe). Le login lui-même n'a pas besoin de nouvelle
--  table : il s'appuie sur Utilisateur (email + mot_de_passe déjà
--  hachés en BCrypt) et sur Spring Security / JWT côté backend.
-- ============================================================

USE gmao;

CREATE TABLE IF NOT EXISTS PasswordResetToken (
    id                INT             NOT NULL AUTO_INCREMENT,
    token             VARCHAR(255)    NOT NULL,
    utilisateur_id    INT             NOT NULL,
    date_expiration   DATETIME        NOT NULL,
    utilise           TINYINT(1)      NOT NULL DEFAULT 0,
    created_at        DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_password_reset_token PRIMARY KEY (id),
    CONSTRAINT uq_password_reset_token UNIQUE (token),
    CONSTRAINT fk_reset_token_utilisateur FOREIGN KEY (utilisateur_id)
        REFERENCES Utilisateur(id)
        ON DELETE CASCADE
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Tokens temporaires de réinitialisation de mot de passe';

CREATE INDEX idx_reset_token_utilisateur ON PasswordResetToken (utilisateur_id);

-- ============================================================
-- Fin du script
-- ============================================================


-- ===== gmao_patch_parametres.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : Paramètres applicatifs (clé-valeur générique)
--  Permet de stocker des réglages configurables sans migration
--  de schéma à chaque nouveau paramètre (taux horaire, seuils
--  par défaut, délais d'alerte...)
-- ============================================================

USE gmao;

CREATE TABLE IF NOT EXISTS ParametreApplication (
    id           INT             NOT NULL AUTO_INCREMENT,
    cle          VARCHAR(100)    NOT NULL,
    valeur       VARCHAR(255)    NOT NULL,
    description  VARCHAR(255),
    updated_at   DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT pk_parametre_application PRIMARY KEY (id),
    CONSTRAINT uq_parametre_cle         UNIQUE (cle)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Réglages configurables de l''application (clé-valeur)';

-- ============================================================
-- Valeurs par défaut
-- ============================================================
INSERT INTO ParametreApplication (cle, valeur, description) VALUES
    ('taux_horaire_defaut', '50.00',
     'Taux horaire de main d''œuvre par défaut (€/h), utilisé pour la facturation'),
    ('seuil_alerte_stock_defaut', '5',
     'Seuil d''alerte par défaut proposé à la création d''une nouvelle pièce détachée'),
    ('delai_alerte_maintenance_defaut_jours', '15',
     'Nombre de jours avant échéance à partir duquel un plan de maintenance est signalé'),
    ('intervalle_maintenance_estimee_jours', '90',
     'Intervalle par défaut (jours) utilisé pour estimer une échéance si aucune fréquence n''est définie');

-- ============================================================
-- Fin du script
-- ============================================================


-- ===== gmao_patch_debloquer_login_test.sql =====
USE gmao;
-- ============================================================
--  GMAO - Patch : hash BCrypt réel pour un compte de test
--  Mot de passe en clair : Password123
--  (change-le évidemment une fois connecté)
-- ============================================================

USE gmao;

UPDATE Utilisateur
SET mot_de_passe = '$2b$10$o5NdMrqQvdDg.t/o3qQ8ReGKDEout84UKyK/MZwnmDFMbpf/B.X9K'
WHERE email = 'alice@gmao.fr';

-- Vérification : la ligne suivante doit renvoyer 1
SELECT id, nom, email, role, actif FROM Utilisateur WHERE email = 'alice@gmao.fr';


-- ===== Comptes de test : mot de passe Password123 pour les 3 utilisateurs =====
USE gmao;
UPDATE Utilisateur
SET mot_de_passe = '$2b$10$o5NdMrqQvdDg.t/o3qQ8ReGKDEout84UKyK/MZwnmDFMbpf/B.X9K', actif = 1
WHERE email IN ('alice@gmao.fr','bob@gmao.fr','clara@gmao.fr');


-- ===== patch_mobile_cloture.sql (clôture mobile : photos, checklist, pièces) =====
-- ============================================================
--  GMAO - Patch : clôture depuis l'application mobile
--  (photos, checklist, pièces consommées)
--
--  Compatible : MariaDB 10.4+ (XAMPP). Idempotent : peut être
--  rejoué sans erreur ni doublon sur une base déjà patchée.
--
--  À appliquer sur une base existante (sans effacer les données) :
--    5-patch-mobile.bat
--  ou :
--    C:\xampp\mysql\bin\mysql.exe -u root --default-character-set=utf8mb4 < gmao-db\sql\patch_mobile_cloture.sql
--
--  Déjà intégré à la fin de gmao_reconstruction_complete.sql
--  (une reconstruction complète donne directement ce schéma).
-- ============================================================

USE gmao;

-- ============================================================
-- 1. Régularisation : colonnes déjà utilisées par le backend
--    (entité Intervention) mais absentes des scripts SQL.
--    Elles existent sans doute déjà dans ta base, créées par
--    Hibernate (spring.jpa.hibernate.ddl-auto=update) : dans ce
--    cas ces lignes ne font rien.
-- ============================================================
ALTER TABLE Intervention
    ADD COLUMN IF NOT EXISTS compte_rendu     TEXT     DEFAULT NULL
        COMMENT 'Compte rendu saisi par le technicien à la clôture',
    ADD COLUMN IF NOT EXISTS signature_base64 LONGTEXT DEFAULT NULL
        COMMENT 'Signature du client (image PNG encodée en base64)',
    ADD COLUMN IF NOT EXISTS facture_id       INT      DEFAULT NULL
        COMMENT 'Facture sur laquelle cette intervention a été facturée (NULL si non facturée)';

ALTER TABLE Intervention
    ADD CONSTRAINT fk_intervention_facture FOREIGN KEY IF NOT EXISTS (facture_id)
        REFERENCES Facture(id);

-- ============================================================
-- 2. NOUVELLE colonne : état de la checklist à la clôture
--    Format JSON : [{"libelle": "Mise en sécurité", "fait": true}, ...]
-- ============================================================
ALTER TABLE Intervention
    ADD COLUMN IF NOT EXISTS checklist_json TEXT DEFAULT NULL
        COMMENT 'Checklist de clôture (JSON : [{"libelle": "...", "fait": true}])';

-- ============================================================
-- 3. NOUVELLE table : photos prises à la clôture (5 maximum,
--    contrôlé par le backend), supprimées avec l'intervention.
-- ============================================================
CREATE TABLE IF NOT EXISTS InterventionPhoto (
    id               INT          NOT NULL AUTO_INCREMENT,
    intervention_id  INT          NOT NULL,
    contenu          LONGBLOB     NOT NULL COMMENT 'Image JPEG/PNG/WEBP, compressée côté mobile (~1280 px)',
    type_mime        VARCHAR(50)  NOT NULL COMMENT 'image/jpeg, image/png ou image/webp',
    taille_octets    INT          NOT NULL,
    created_at       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_intervention_photo PRIMARY KEY (id),
    KEY idx_photo_intervention_id (intervention_id),
    CONSTRAINT fk_photo_intervention FOREIGN KEY (intervention_id)
                                     REFERENCES Intervention(id)
                                     ON DELETE CASCADE,
    CONSTRAINT chk_photo_taille      CHECK (taille_octets > 0)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci
  COMMENT='Photos prises par le technicien à la clôture d''une intervention';

-- ============================================================
-- Rien à changer pour les pièces consommées : les tables
-- PieceUtilisee, StockVehicule et MouvementStock existent déjà.
-- Un écart de stock (quantité consommée > stock connu) est
-- tracé par un MouvementStock de type AJUSTEMENT commenté.
-- ============================================================

-- Vérification : doit lister checklist_json, compte_rendu, facture_id, signature_base64
SELECT COLUMN_NAME
FROM information_schema.COLUMNS
WHERE TABLE_SCHEMA = 'gmao'
  AND TABLE_NAME = 'intervention'
  AND COLUMN_NAME IN ('compte_rendu', 'signature_base64', 'facture_id', 'checklist_json')
ORDER BY COLUMN_NAME;

-- ============================================================
-- Fin du patch
-- ============================================================
