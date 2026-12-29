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
