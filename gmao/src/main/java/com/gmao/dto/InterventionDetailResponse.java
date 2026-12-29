package com.gmao.dto;

import com.gmao.entity.TypeIntervention;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;

import java.time.LocalDateTime;
import java.util.List;

/**
 * Fiche complète d'une intervention pour l'application mobile
 * (GET /api/interventions/{id}/detail) : l'intervention, ce qui a été
 * enregistré à la clôture et l'historique de l'équipement.
 *
 * <p>Séparé de {@link InterventionResponse} pour ne pas alourdir les listes.
 * Le contenu de la signature et des photos n'est pas renvoyé (seulement leur
 * présence et leur nombre), ni aucun prix.</p>
 */
@Data
@Builder
public class InterventionDetailResponse {

    private InterventionResponse intervention;

    // ── Données de clôture (vides tant que l'intervention n'est pas clôturée) ──
    private String               compteRendu;
    private List<PointChecklist> checklist;
    private boolean              signaturePresente;
    private long                 nombrePhotos;
    private List<Piece>          piecesUtilisees;

    /** Dernières interventions réalisées sur le même équipement, la plus récente en premier. */
    private List<LigneHistorique> historique;

    /** Un point de la checklist, tel qu'enregistré dans la colonne checklist_json. */
    public record PointChecklist(String libelle, boolean fait) {
    }

    @Data
    @AllArgsConstructor
    public static class Piece {
        private Integer pieceId;
        private String  reference;
        private String  nom;
        private Integer quantite;
    }

    @Data
    @AllArgsConstructor
    public static class LigneHistorique {
        private Integer          id;
        private String           titre;
        private TypeIntervention type;
        /** Date de fin, ou date de début si la fin n'a pas été renseignée. */
        private LocalDateTime    date;
        private String           technicienNom;
        private String           compteRendu;
    }
}
