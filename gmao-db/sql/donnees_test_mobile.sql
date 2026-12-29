-- ============================================================
--  GMAO - Données de test pour l'application mobile (OPTIONNEL)
--
--  Dates RELATIVES au jour où le script est lancé : relance-le
--  le jour où tu testes pour avoir des interventions « aujourd'hui ».
--
--  Rejouable : supprime d'abord les interventions de test
--  précédentes (titre commençant par « [Test mobile] ») et ne
--  fait que compléter le stock (jamais de baisse).
--
--  Prérequis : base gmao avec patch_mobile_cloture.sql appliqué
--  (ou reconstruite avec gmao_reconstruction_complete.sql).
--
--  Lancement : 6-donnees-test-mobile.bat
--  ou : C:\xampp\mysql\bin\mysql.exe -u root --default-character-set=utf8mb4 < gmao-db\sql\donnees_test_mobile.sql
-- ============================================================

USE gmao;

SET @alice = (SELECT id FROM Utilisateur WHERE email = 'alice@gmao.fr');
SET @bob   = (SELECT id FROM Utilisateur WHERE email = 'bob@gmao.fr');
SET @clara = (SELECT id FROM Utilisateur WHERE email = 'clara@gmao.fr');

-- Équipements du script de reconstruction (par numéro de série)
SET @compresseur = (SELECT id FROM Equipement WHERE numero_serie = 'SN-2024-001'); -- Usine Paris Nord
SET @pompe       = (SELECT id FROM Equipement WHERE numero_serie = 'SN-2023-042'); -- Usine Paris Nord
SET @cvc         = (SELECT id FROM Equipement WHERE numero_serie = 'SN-2022-118'); -- Entrepôt Lyon Sud
SET @groupe      = (SELECT id FROM Equipement WHERE numero_serie = 'SN-2021-007'); -- Atelier Lyon Est

-- ============================================================
-- 1. Nettoyage des interventions de test précédentes
--    (les photos partent avec, les mouvements de stock restent
--    dans l'historique avec intervention_id à NULL)
-- ============================================================
DELETE pu FROM PieceUtilisee pu
    JOIN Intervention i ON i.id = pu.intervention_id
    WHERE i.titre LIKE '[Test mobile]%';

DELETE FROM Intervention WHERE titre LIKE '[Test mobile]%';

-- ============================================================
-- 2. Interventions à faire : aujourd'hui et à venir
-- ============================================================
INSERT INTO Intervention (titre, description, type, statut, date_debut, duree_estimee, equipement_id, technicien_id) VALUES
    -- bob : aujourd'hui (Usine Paris Nord)
    ('[Test mobile] Contrôle pression compresseur',
     'Vérifier la pression de service et l''absence de fuite sur le circuit d''air.',
     'PREVENTIF', 'A_FAIRE',  CURDATE() + INTERVAL 8 HOUR,                        45,  @compresseur, @bob),
    ('[Test mobile] Fuite pompe hydraulique',
     'Fuite signalée par le client au niveau du joint principal. Prévoir des joints toriques.',
     'CURATIF',   'EN_COURS', CURDATE() + INTERVAL 10 HOUR + INTERVAL 30 MINUTE,  90,  @pompe,       @bob),
    ('[Test mobile] Remplacement filtre à air',
     'Remplacer le filtre à air du compresseur et noter le compteur horaire.',
     'PREVENTIF', 'A_FAIRE',  CURDATE() + INTERVAL 14 HOUR,                       60,  @compresseur, @bob),

    -- bob : à venir
    ('[Test mobile] Contrôle pompe après réparation',
     'Contrôle d''étanchéité une semaine après le changement de joint.',
     'PREVENTIF', 'A_FAIRE',  CURDATE() + INTERVAL 1 DAY + INTERVAL 9 HOUR,       60,  @pompe,       @bob),
    ('[Test mobile] Vidange compresseur',
     'Vidange d''huile programmée (huile compresseur 5 L).',
     'PREVENTIF', 'A_FAIRE',  CURDATE() + INTERVAL 3 DAY + INTERVAL 11 HOUR,      90,  @compresseur, @bob),

    -- clara : aujourd'hui (Lyon)
    ('[Test mobile] Nettoyage batteries CVC',
     'Nettoyage des batteries et contrôle des filtres du système CVC.',
     'PREVENTIF', 'A_FAIRE',  CURDATE() + INTERVAL 9 HOUR,                        60,  @cvc,         @clara),
    ('[Test mobile] Groupe électrogène ne démarre plus',
     'Le groupe ne démarre plus depuis ce matin. Contrôler batterie, fusibles et démarreur.',
     'CURATIF',   'A_FAIRE',  CURDATE() + INTERVAL 15 HOUR,                       120, @groupe,      @clara),

    -- clara : à venir
    ('[Test mobile] Remplacement courroie CVC',
     'Courroie usée signalée lors du dernier passage.',
     'PREVENTIF', 'A_FAIRE',  CURDATE() + INTERVAL 2 DAY + INTERVAL 8 HOUR,       60,  @cvc,         @clara);

-- ============================================================
-- 3. Interventions terminées (onglet « Terminées »)
-- ============================================================
INSERT INTO Intervention (titre, description, type, statut, date_debut, date_fin, duree_estimee,
                          equipement_id, technicien_id, compte_rendu, checklist_json) VALUES
    ('[Test mobile] Graissage compresseur',
     'Graissage des paliers du compresseur.',
     'PREVENTIF', 'REALISE',
     CURDATE() - INTERVAL 1 DAY + INTERVAL 9 HOUR,
     CURDATE() - INTERVAL 1 DAY + INTERVAL 10 HOUR,
     60, @compresseur, @bob,
     'Graissage effectué sur les 4 paliers. Aucun bruit anormal.',
     '[{"libelle": "Mise en sécurité (EPI, consignation)", "fait": true}, {"libelle": "Diagnostic visuel de l''équipement", "fait": true}, {"libelle": "Intervention technique selon consigne", "fait": true}, {"libelle": "Nettoyage de la zone de travail", "fait": true}]'),
    ('[Test mobile] Remplacement fusibles armoire',
     'Fusibles grillés sur l''armoire du groupe électrogène.',
     'CURATIF', 'REALISE',
     CURDATE() - INTERVAL 2 DAY + INTERVAL 14 HOUR,
     CURDATE() - INTERVAL 2 DAY + INTERVAL 15 HOUR + INTERVAL 30 MINUTE,
     90, @groupe, @clara,
     '2 fusibles 10 A remplacés, essais de démarrage OK.',
     '[{"libelle": "Mise en sécurité (EPI, consignation)", "fait": true}, {"libelle": "Diagnostic visuel de l''équipement", "fait": true}, {"libelle": "Intervention technique selon consigne", "fait": true}, {"libelle": "Nettoyage de la zone de travail", "fait": false}]');

-- ============================================================
-- 4. Catalogue : quelques pièces de plus (ignorées si la
--    référence existe déjà)
-- ============================================================
INSERT IGNORE INTO PieceDetachee (reference, nom, prix_unitaire, seuil_alerte) VALUES
    ('COU-A42', 'Courroie trapézoïdale A42',  18.90, 2),
    ('FUS-10A', 'Fusible 10 A',                1.20, 5),
    ('HUI-5L',  'Huile compresseur 5 L',      39.00, 2),
    ('BAT-12V', 'Batterie 12 V 70 Ah',       129.00, 1);

-- ============================================================
-- 5. Stock des véhicules de bob ET de clara
--    Complète jusqu'à la quantité indiquée (ne baisse jamais un
--    stock existant). Chaque complément est tracé par un
--    mouvement APPROVISIONNEMENT, comme depuis l'interface web.
-- ============================================================
DROP TEMPORARY TABLE IF EXISTS tmp_stock_test;
CREATE TEMPORARY TABLE tmp_stock_test (
    technicien_id INT          NOT NULL,
    reference     VARCHAR(100) NOT NULL,
    qte_test      INT          NOT NULL
);

INSERT INTO tmp_stock_test (technicien_id, reference, qte_test) VALUES
    (@bob,   'FIL-001',  5),
    (@bob,   'POM-120',  1),   -- au seuil d'alerte : affichée « critique »
    (@bob,   'JNT-O-50', 20),
    (@bob,   'HUI-5L',   3),
    (@bob,   'COU-A42',  2),
    (@clara, 'FIL-001',  4),
    (@clara, 'JNT-O-50', 12),
    (@clara, 'COU-A42',  3),
    (@clara, 'FUS-10A',  10),
    (@clara, 'BAT-12V',  1);   -- au seuil d'alerte : affichée « critique »

INSERT INTO MouvementStock (technicien_id, piece_id, type_mouvement, quantite, utilisateur_id, commentaire)
SELECT t.technicien_id, p.id, 'APPROVISIONNEMENT', t.qte_test - COALESCE(s.quantite, 0), @alice,
       'Réassort données de test mobile'
FROM tmp_stock_test t
JOIN PieceDetachee p ON p.reference = t.reference
LEFT JOIN StockVehicule s ON s.technicien_id = t.technicien_id AND s.piece_id = p.id
WHERE t.qte_test > COALESCE(s.quantite, 0);

INSERT INTO StockVehicule (technicien_id, piece_id, quantite)
SELECT t.technicien_id, p.id, t.qte_test
FROM tmp_stock_test t
JOIN PieceDetachee p ON p.reference = t.reference
ON DUPLICATE KEY UPDATE quantite = GREATEST(quantite, VALUES(quantite));

DROP TEMPORARY TABLE IF EXISTS tmp_stock_test;

-- ============================================================
-- Vérification
-- ============================================================
SELECT u.nom AS technicien,
       SUM(DATE(i.date_debut) = CURDATE())  AS aujourdhui,
       SUM(DATE(i.date_debut) > CURDATE())  AS a_venir,
       SUM(i.statut = 'REALISE')            AS terminees
FROM Intervention i
JOIN Utilisateur u ON u.id = i.technicien_id
WHERE i.titre LIKE '[Test mobile]%'
GROUP BY u.nom;

SELECT u.nom AS technicien, p.reference, p.nom AS piece, s.quantite
FROM StockVehicule s
JOIN Utilisateur u ON u.id = s.technicien_id
JOIN PieceDetachee p ON p.id = s.piece_id
WHERE u.email IN ('bob@gmao.fr', 'clara@gmao.fr')
ORDER BY u.nom, p.reference;

-- ============================================================
-- Fin du script
-- ============================================================
