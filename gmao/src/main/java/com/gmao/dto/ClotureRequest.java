package com.gmao.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.Data;

import java.time.Instant;
import java.util.List;

/**
 * DTO reçu depuis l'application mobile lors de la clôture d'une intervention
 * ({@code POST /api/interventions/{id}/cloturer}).
 *
 * <pre>
 * {
 *   "compteRendu": "Filtre remplacé, essais OK",          // obligatoire
 *   "signatureBase64": "iVBORw0KGgo...",                   // obligatoire, PNG
 *   "checklist": [{"libelle": "Mise en sécurité", "fait": true}],
 *   "photos": ["/9j/4AAQSkZJRg...", "..."],                // 5 max, JPEG/PNG/WEBP
 *   "pieces": [{"pieceId": 1, "quantite": 2}],
 *   "dateCloture": "2026-12-22T09:15:00Z"                  // facultatif, clôture faite hors ligne
 * }
 * </pre>
 *
 * <p>Les images peuvent être envoyées en base64 « brut » ou sous forme de
 * data URI ({@code data:image/jpeg;base64,...}).</p>
 */
@Data
public class ClotureRequest {

    /** Nombre maximum de photos par clôture. */
    public static final int PHOTOS_MAX = 5;

    @NotBlank(message = "Le compte rendu est obligatoire.")
    @Size(max = 10000, message = "Le compte rendu ne doit pas dépasser 10 000 caractères.")
    private String compteRendu;

    @NotBlank(message = "La signature du client est obligatoire.")
    private String signatureBase64;

    @Valid
    @Size(max = 50, message = "La checklist ne peut pas dépasser 50 points.")
    private List<ChecklistItem> checklist;

    @Size(max = PHOTOS_MAX, message = "5 photos maximum par intervention.")
    private List<String> photos;

    /**
     * Ancien champ (une seule photo), conservé pour compatibilité avec les
     * anciennes versions de l'application mobile. S'il est renseigné, il est
     * ajouté à {@link #photos} (le total reste limité à 5).
     */
    private String photoBase64;

    @Valid
    @Size(max = 50, message = "50 lignes de pièces maximum par clôture.")
    private List<PieceConsommee> pieces;

    /**
     * Heure réelle de la clôture (UTC), envoyée quand elle a été faite sans
     * réseau et transmise plus tard. Absente : heure de réception.
     */
    private Instant dateCloture;

    /** Un point de la checklist de clôture. */
    @Data
    public static class ChecklistItem {

        @NotBlank(message = "Chaque point de la checklist doit avoir un libellé.")
        @Size(max = 255, message = "Un point de la checklist ne doit pas dépasser 255 caractères.")
        private String libelle;

        private boolean fait;
    }

    /** Une pièce du stock véhicule consommée pendant l'intervention. */
    @Data
    public static class PieceConsommee {

        @NotNull(message = "Chaque pièce consommée doit indiquer son identifiant (pieceId).")
        private Integer pieceId;

        @NotNull(message = "Chaque pièce consommée doit indiquer une quantité.")
        @Min(value = 1, message = "La quantité d'une pièce consommée doit être au moins 1.")
        private Integer quantite;
    }
}
