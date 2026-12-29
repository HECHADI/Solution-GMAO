package com.gmao.service.impl;
import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.gmao.dto.AssignationRequest;
import com.gmao.dto.ClotureRequest;
import com.gmao.dto.DatesMajRequest;
import com.gmao.dto.InterventionDetailResponse;
import com.gmao.dto.InterventionRequest;
import com.gmao.dto.InterventionResponse;
import com.gmao.dto.TrajetInfo;
import com.gmao.entity.*;
import com.gmao.event.InterventionRealiseeEvent;
import com.gmao.exception.AccesInterditException;
import com.gmao.exception.BusinessException;
import com.gmao.exception.NonAuthentifieException;
import com.gmao.exception.ResourceNotFoundException;
import com.gmao.service.StockService;
import com.gmao.service.repository.EquipementRepository;
import com.gmao.service.repository.InterventionPhotoRepository;
import com.gmao.service.repository.InterventionRepository;
import com.gmao.service.repository.PieceDetacheeRepository;
import com.gmao.service.repository.PieceUtiliseeRepository;
import com.gmao.service.repository.UtilisateurRepository;
import com.gmao.service.InterventionService;
import com.gmao.service.PlanMaintenanceService;
import com.gmao.service.RoutingService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;

/**
 * Implémentation du service de gestion des interventions.
 */
@Service
@RequiredArgsConstructor
@Slf4j
@Transactional(readOnly = true)   // Toutes les méthodes sont read-only par défaut
public class InterventionServiceImpl implements InterventionService {

    /** Taille maximale d'une photo de clôture, une fois décodée (compressée côté mobile à ~1280 px). */
    private static final int TAILLE_PHOTO_MAX_OCTETS = 5 * 1024 * 1024;

    /** Taille maximale de la signature du client, une fois décodée. */
    private static final int TAILLE_SIGNATURE_MAX_OCTETS = 1024 * 1024;

    /** Nombre d'interventions passées affichées dans la fiche mobile. */
    private static final int HISTORIQUE_MAX = 10;

    private final InterventionRepository  interventionRepository;
    private final EquipementRepository    equipementRepository;
    private final UtilisateurRepository   utilisateurRepository;
    private final PieceDetacheeRepository pieceDetacheeRepository;
    private final InterventionPhotoRepository interventionPhotoRepository;
    private final PieceUtiliseeRepository pieceUtiliseeRepository;
    private final RoutingService          routingService;
    private final ApplicationEventPublisher eventPublisher;
    private final PlanMaintenanceService planMaintenanceService;
    private final StockService            stockService;
    private final ObjectMapper            objectMapper;

    // ── Création ──────────────────────────────────────────────────────────────

    @Override
    @Transactional
    public InterventionResponse creer(InterventionRequest request) {
        log.info("Création d'une intervention '{}' pour l'équipement id={}", request.getTitre(), request.getEquipementId());

        Equipement equipement = equipementRepository.findById(request.getEquipementId())
            .orElseThrow(() -> new ResourceNotFoundException("Équipement", request.getEquipementId()));

        Intervention intervention = Intervention.builder()
            .titre(request.getTitre())
            .description(request.getDescription())
            .type(request.getType())
            .dateDebut(request.getDateDebut())
            .dateFin(request.getDateFin())
            .dureeEstimee(request.getDureeEstimee())
            .equipement(equipement)
            .build();

        // Technicien optionnel à la création
        if (request.getTechnicienId() != null) {
            intervention.setTechnicien(validerEtChargerTechnicien(request.getTechnicienId()));
        }

        // Déduction du statut initial selon les dates fournies
        intervention.setStatut(deduireStatutInitial(request));

        // Calcul du temps de trajet
        mettreAJourTrajet(intervention);

        Intervention saved = interventionRepository.save(intervention);
        log.info("Intervention créée avec l'id={}", saved.getId());
        return InterventionResponse.fromEntity(saved);
    }

    // ── Lectures ──────────────────────────────────────────────────────────────

    @Override
    public List<InterventionResponse> listerTout() {
        return interventionRepository.findAll()
            .stream()
            .map(InterventionResponse::fromEntity)
            .toList();
    }

    @Override
    public InterventionResponse trouverParId(Integer id) {
        Intervention intervention = interventionRepository.findByIdWithDetails(id)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", id));
        return InterventionResponse.fromEntity(intervention);
    }

    @Override
    public InterventionDetailResponse consulterDetail(Integer id, String emailUtilisateur) {
        Utilisateur utilisateur = chargerUtilisateurConnecte(emailUtilisateur);
        Intervention intervention = interventionRepository.findByIdWithDetails(id)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", id));
        if (!RoleUtilisateur.MANAGER.equals(utilisateur.getRole())) {
            verifierTechnicienAssigne(intervention, utilisateur);
        }

        return InterventionDetailResponse.builder()
            .intervention(InterventionResponse.fromEntity(intervention))
            .compteRendu(intervention.getCompteRendu())
            .checklist(lireChecklist(intervention))
            .signaturePresente(intervention.getSignatureBase64() != null
                && !intervention.getSignatureBase64().isBlank())
            .nombrePhotos(interventionPhotoRepository.countByInterventionId(id))
            .piecesUtilisees(pieceUtiliseeRepository.findPiecesPourFiche(id))
            .historique(interventionRepository.findHistoriqueEquipement(
                intervention.getEquipement().getId(), id, PageRequest.of(0, HISTORIQUE_MAX)))
            .build();
    }

    @Override
    public List<InterventionResponse> listerParEquipement(Integer equipementId) {
        if (!equipementRepository.existsById(equipementId)) {
            throw new ResourceNotFoundException("Équipement", equipementId);
        }
        return interventionRepository.findByEquipementId(equipementId)
            .stream()
            .map(InterventionResponse::fromEntity)
            .toList();
    }

    @Override
    public List<InterventionResponse> listerParTechnicien(Integer technicienId) {
        if (!utilisateurRepository.existsById(technicienId)) {
            throw new ResourceNotFoundException("Technicien", technicienId);
        }
        return interventionRepository.findByTechnicienIdWithDetails(technicienId)
            .stream()
            .map(InterventionResponse::fromEntity)
            .toList();
    }

    @Override
    public List<InterventionResponse> listerNonAssignees() {
        return interventionRepository.findByTechnicienIsNull()
            .stream()
            .map(InterventionResponse::fromEntity)
            .toList();
    }

    // ── Assignation d'un technicien ───────────────────────────────────────────

    @Override
    @Transactional
    public InterventionResponse assignerTechnicien(Integer interventionId, AssignationRequest request) {
        log.info("Assignation du technicien id={} à l'intervention id={}", request.getTechnicienId(), interventionId);

        Intervention intervention = interventionRepository.findByIdWithDetails(interventionId)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", interventionId));

        // Règle métier : une intervention REALISE ne peut plus être réassignée
        if (StatutIntervention.REALISE.equals(intervention.getStatut())) {
            throw new BusinessException("Impossible d'assigner un technicien à une intervention déjà réalisée");
        }

        Utilisateur technicien = validerEtChargerTechnicien(request.getTechnicienId());

        intervention.setTechnicien(technicien);

        // Passage automatique en EN_COURS si l'intervention était A_FAIRE
        if (StatutIntervention.A_FAIRE.equals(intervention.getStatut()) && intervention.getDateDebut() != null) {
            intervention.setStatut(StatutIntervention.EN_COURS);
            log.info("Intervention id={} passée en EN_COURS suite à l'assignation", interventionId);
        }

        // Recalcul du trajet avec le nouveau technicien
        mettreAJourTrajet(intervention);

        Intervention saved = interventionRepository.save(intervention);
        log.info("Technicien '{}' assigné à l'intervention '{}'", technicien.getNom(), intervention.getTitre());
        return InterventionResponse.fromEntity(saved);
    }

    // ── Mise à jour des dates ─────────────────────────────────────────────────

    @Override
    @Transactional
    public InterventionResponse mettreAJourDates(Integer interventionId, DatesMajRequest request) {
        log.info("Mise à jour des dates de l'intervention id={}", interventionId);

        Intervention intervention = interventionRepository.findByIdWithDetails(interventionId)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", interventionId));

        // Règle métier : une intervention réalisée ne peut plus être modifiée
        if (StatutIntervention.REALISE.equals(intervention.getStatut())) {
            throw new BusinessException("Impossible de modifier les dates d'une intervention déjà réalisée");
        }

        // Application des dates fournies (null = pas de changement)
        if (request.getDateDebut() != null) {
            intervention.setDateDebut(request.getDateDebut());
        }
        if (request.getDateFin() != null) {
            intervention.setDateFin(request.getDateFin());
        }
        if (request.getDureeEstimee() != null) {
            intervention.setDureeEstimee(request.getDureeEstimee());
        }

        // Validation de la cohérence après mise à jour
        if (intervention.getDateDebut() != null && intervention.getDateFin() != null) {
            if (!intervention.getDateDebut().isBefore(intervention.getDateFin())) {
                throw new BusinessException("La date de début doit être antérieure à la date de fin");
            }
        }

        // ── Mise à jour automatique du statut ──────────────────────────────
        // dateFin renseignée → REALISE (prioritaire)
        if (intervention.getDateFin() != null) {
            intervention.setStatut(StatutIntervention.REALISE);
            log.info("Intervention id={} marquée REALISE (dateFin renseignée)", interventionId);
        }
        // dateDebut renseignée sans dateFin → EN_COURS (si A_FAIRE)
        else if (intervention.getDateDebut() != null
                 && StatutIntervention.A_FAIRE.equals(intervention.getStatut())) {
            intervention.setStatut(StatutIntervention.EN_COURS);
            log.info("Intervention id={} passée EN_COURS (dateDebut renseignée)", interventionId);
        }

        // Recalcul du trajet car les dates ont changé
        mettreAJourTrajet(intervention);

        Intervention saved = interventionRepository.save(intervention);
        return InterventionResponse.fromEntity(saved);
    }

    // ── Mise à jour manuelle du statut ────────────────────────────────────────

    @Override
    @Transactional
    public InterventionResponse mettreAJourStatut(Integer interventionId, StatutIntervention statut) {
        log.info("Changement de statut de l'intervention id={} → {}", interventionId, statut);

        Intervention intervention = interventionRepository.findByIdWithDetails(interventionId)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", interventionId));

        intervention.setStatut(statut);
         if (intervention.getStatut() == StatutIntervention.REALISE) {

             planMaintenanceService.recalculerApresRealisation(intervention);
         }
        Intervention saved = interventionRepository.save(intervention);
        return InterventionResponse.fromEntity(saved);
    }

    // ── Démarrage de l'intervention (depuis Mobile) ───────────────────────────

    @Override
    @Transactional
    public InterventionResponse demarrer(Integer interventionId, String emailUtilisateur) {
        // Verrou en PREMIER : deux appuis rapides ne démarrent pas deux fois
        String statutEnBase = interventionRepository.verrouillerEtLireStatut(interventionId)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", interventionId));

        Utilisateur utilisateur = chargerUtilisateurConnecte(emailUtilisateur);
        Intervention intervention = interventionRepository.findByIdWithDetails(interventionId)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", interventionId));
        verifierTechnicienAssigne(intervention, utilisateur);

        if (StatutIntervention.EN_COURS.name().equals(statutEnBase)) {
            throw new BusinessException("Cette intervention est déjà en cours.");
        }
        if (StatutIntervention.REALISE.name().equals(statutEnBase)) {
            throw new BusinessException("Cette intervention est déjà clôturée.");
        }

        // La date de début planifiée n'est pas modifiée (c'est l'heure affichée dans le planning web)
        intervention.setStatut(StatutIntervention.EN_COURS);
        Intervention saved = interventionRepository.save(intervention);
        log.info("Intervention id={} démarrée par {}", interventionId, utilisateur.getEmail());
        return InterventionResponse.fromEntity(saved);
    }

    // ── Clôture de l'intervention (depuis Mobile) ─────────────────────────────

    /**
     * Toute la clôture se fait dans cette transaction : si une étape échoue
     * (pièce introuvable, photo invalide, contrainte de base…), l'exception
     * annule tout (aucune pièce consommée, aucune photo, statut inchangé) et
     * aucun rapport PDF n'est envoyé (listener déclenché après commit).
     */
    @Override
    @Transactional
    public InterventionResponse cloturer(Integer interventionId, ClotureRequest request, String emailUtilisateur) {
        log.info("Clôture de l'intervention id={}", interventionId);

        // 1. Verrou en PREMIER (avant toute autre lecture de la transaction) : une
        //    seconde clôture simultanée attend la fin de celle-ci puis lit REALISE.
        String statutEnBase = interventionRepository.verrouillerEtLireStatut(interventionId)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", interventionId));

        // 2. Droits : seul le technicien assigné peut clôturer
        Utilisateur utilisateur = chargerUtilisateurConnecte(emailUtilisateur);
        Intervention intervention = interventionRepository.findByIdWithDetails(interventionId)
            .orElseThrow(() -> new ResourceNotFoundException("Intervention", interventionId));
        verifierTechnicienAssigne(intervention, utilisateur);

        if (StatutIntervention.REALISE.name().equals(statutEnBase)) {
            throw new BusinessException("Cette intervention est déjà clôturée.");
        }

        // 3. Validation et décodage de tout ce qui est envoyé, AVANT la moindre écriture
        String signature = normaliserSignature(request.getSignatureBase64());
        List<InterventionPhoto> photos = preparerPhotos(intervention, request);
        String checklistJson = serialiserChecklist(request.getChecklist());
        Map<Integer, Integer> pieces = regrouperPieces(request.getPieces());

        // 4. Données de clôture
        intervention.setCompteRendu(request.getCompteRendu().trim());
        intervention.setSignatureBase64(signature);
        intervention.setChecklistJson(checklistJson);

        // 5. Pièces consommées : PieceUtilisee (facturation) + décrément du stock véhicule
        Integer technicienId = intervention.getTechnicien().getId();
        pieces.forEach((pieceId, quantite) -> {
            PieceDetachee piece = pieceDetacheeRepository.findById(pieceId)
                .orElseThrow(() -> new ResourceNotFoundException("Pièce détachée", pieceId));
            intervention.getPiecesUtilisees().add(PieceUtilisee.builder()
                .intervention(intervention)
                .pieceDetachee(piece)
                .quantite(quantite)
                .build());
            stockService.consommer(technicienId, pieceId, quantite, interventionId);
        });

        // 6. Statut, date de fin et prochaine échéance du plan de maintenance éventuel
        intervention.setStatut(StatutIntervention.REALISE);
        horodaterFin(intervention, request.getDateCloture());
        planMaintenanceService.recalculerApresRealisation(intervention);

        // 7. Écriture (flush immédiat : une contrainte violée lève l'exception ICI, dans la transaction)
        interventionPhotoRepository.saveAll(photos);
        Intervention saved = interventionRepository.saveAndFlush(intervention);
        log.info("Intervention id={} clôturée par {} : {} photo(s), {} ligne(s) de pièces, checklist {}",
            interventionId, utilisateur.getEmail(), photos.size(), pieces.size(),
            checklistJson != null ? "enregistrée" : "absente");

        // 8. PDF + email, déclenchés seulement après le commit (voir InterventionRealiseeListener)
        eventPublisher.publishEvent(new InterventionRealiseeEvent(this, saved));

        return InterventionResponse.fromEntity(saved);
    }

    // ── Suppression ───────────────────────────────────────────────────────────

    @Override
    @Transactional
    public void supprimer(Integer id) {
        if (!interventionRepository.existsById(id)) {
            throw new ResourceNotFoundException("Intervention", id);
        }
        interventionRepository.deleteById(id);
        log.info("Intervention id={} supprimée", id);

    }

    // ── Méthodes privées ──────────────────────────────────────────────────────

    /**
     * Charge un utilisateur et vérifie qu'il possède le rôle TECHNICIEN.
     */
    private Utilisateur validerEtChargerTechnicien(Integer technicienId) {
        Utilisateur technicien = utilisateurRepository.findById(technicienId)
            .orElseThrow(() -> new ResourceNotFoundException("Technicien", technicienId));

        if (!RoleUtilisateur.TECHNICIEN.equals(technicien.getRole())) {
            throw new BusinessException(
                "L'utilisateur '" + technicien.getNom() + "' n'a pas le rôle TECHNICIEN"
            );
        }
        if (!technicien.isActif()) {
            throw new BusinessException(
                "Le technicien '" + technicien.getNom() + "' est désactivé"
            );
        }
        return technicien;
    }

    /**
     * Charge l'utilisateur correspondant au token (email). Sans token valide,
     * la requête est refusée en 401 « Session expirée ».
     */
    private Utilisateur chargerUtilisateurConnecte(String email) {
        if (email == null || email.isBlank()) {
            throw new NonAuthentifieException();
        }
        Utilisateur utilisateur = utilisateurRepository.findByEmailIgnoreCase(email)
            .orElseThrow(NonAuthentifieException::new);
        if (!utilisateur.isActif()) {
            throw new AccesInterditException("Ce compte a été désactivé.");
        }
        return utilisateur;
    }

    /** Seul le technicien assigné à l'intervention peut la démarrer ou la clôturer. */
    private static void verifierTechnicienAssigne(Intervention intervention, Utilisateur utilisateur) {
        if (intervention.getTechnicien() == null) {
            throw new AccesInterditException("Cette intervention n'est assignée à aucun technicien.");
        }
        if (!intervention.getTechnicien().getId().equals(utilisateur.getId())) {
            throw new AccesInterditException("Cette intervention n'est pas assignée à votre compte.");
        }
    }

    /**
     * Renseigne la date de fin si elle est vide : heure réelle d'une clôture
     * faite hors ligne ({@code dateCloture}), sinon maintenant.
     *
     * <p>La base impose {@code date_debut < date_fin} (contrainte chk_intervention_dates).
     * Si le technicien clôture AVANT l'heure de début planifiée (arrivé en avance),
     * la date de début est ramenée à « fin − durée estimée » (1 minute si aucune
     * durée) pour rester cohérente, au lieu de bloquer la clôture.</p>
     */
    private static void horodaterFin(Intervention intervention, Instant dateCloture) {
        if (intervention.getDateFin() == null) {
            intervention.setDateFin(heureDeFin(intervention, dateCloture));
        }
        LocalDateTime debut = intervention.getDateDebut();
        if (debut != null && !debut.isBefore(intervention.getDateFin())) {
            Integer duree = intervention.getDureeEstimee();
            long minutes = duree != null && duree > 0 ? duree : 1;
            LocalDateTime nouveauDebut = intervention.getDateFin().minusMinutes(minutes);
            log.info("Intervention id={} clôturée avant son début planifié ({}) : date de début ramenée à {}",
                intervention.getId(), debut, nouveauDebut);
            intervention.setDateDebut(nouveauDebut);
        }
    }

    /** Heure du téléphone si elle est plausible, sinon heure du serveur (horloge du téléphone déréglée). */
    private static LocalDateTime heureDeFin(Intervention intervention, Instant dateCloture) {
        // Précision à la seconde, comme la colonne DATETIME (sinon la comparaison peut différer en base)
        LocalDateTime maintenant = LocalDateTime.now().truncatedTo(ChronoUnit.SECONDS);
        if (dateCloture == null) {
            return maintenant;
        }
        LocalDateTime fin = LocalDateTime.ofInstant(dateCloture, ZoneId.systemDefault())
            .truncatedTo(ChronoUnit.SECONDS);
        LocalDateTime creation = intervention.getCreatedAt();
        if (fin.isAfter(maintenant) || (creation != null && fin.isBefore(creation))) {
            log.warn("Intervention id={} : heure de clôture du téléphone ignorée ({}), heure du serveur utilisée",
                intervention.getId(), fin);
            return maintenant;
        }
        return fin;
    }

    /** Décode et contrôle la signature (PNG ou JPEG) ; stockée en base64 sans préfixe data:. */
    private static String normaliserSignature(String signatureBase64) {
        byte[] octets = decoderBase64(signatureBase64, "La signature");
        if (octets.length == 0) {
            throw new BusinessException("La signature du client est obligatoire.");
        }
        if (octets.length > TAILLE_SIGNATURE_MAX_OCTETS) {
            throw new BusinessException("La signature dépasse 1 Mo (" + enMo(octets.length) + " Mo).");
        }
        String type = detecterTypeMime(octets);
        if (!"image/png".equals(type) && !"image/jpeg".equals(type)) {
            throw new BusinessException("La signature doit être une image PNG ou JPEG.");
        }
        return Base64.getEncoder().encodeToString(octets);
    }

    /**
     * Décode et contrôle les photos ({@code photos} + ancien champ {@code photoBase64}) :
     * 5 maximum, 5 Mo maximum chacune, format JPEG, PNG ou WEBP.
     */
    private static List<InterventionPhoto> preparerPhotos(Intervention intervention, ClotureRequest request) {
        List<String> brutes = new ArrayList<>();
        if (request.getPhotos() != null) {
            request.getPhotos().stream()
                .filter(p -> p != null && !p.isBlank())
                .forEach(brutes::add);
        }
        if (request.getPhotoBase64() != null && !request.getPhotoBase64().isBlank()) {
            brutes.add(request.getPhotoBase64());
        }
        if (brutes.size() > ClotureRequest.PHOTOS_MAX) {
            throw new BusinessException(ClotureRequest.PHOTOS_MAX + " photos maximum par intervention ("
                + brutes.size() + " reçues).");
        }

        List<InterventionPhoto> photos = new ArrayList<>();
        for (int i = 0; i < brutes.size(); i++) {
            String libelle = "La photo n°" + (i + 1);
            byte[] contenu = decoderBase64(brutes.get(i), libelle);
            if (contenu.length == 0) {
                throw new BusinessException(libelle + " est vide.");
            }
            if (contenu.length > TAILLE_PHOTO_MAX_OCTETS) {
                throw new BusinessException(libelle + " dépasse 5 Mo (" + enMo(contenu.length)
                    + " Mo) : réduis sa taille avant l'envoi.");
            }
            String typeMime = detecterTypeMime(contenu);
            if (typeMime == null) {
                throw new BusinessException(libelle + " n'est pas au format JPEG, PNG ou WEBP.");
            }
            photos.add(InterventionPhoto.builder()
                .intervention(intervention)
                .contenu(contenu)
                .typeMime(typeMime)
                .tailleOctets(contenu.length)
                .build());
        }
        return photos;
    }

    /** Checklist → JSON {@code [{"libelle": "...", "fait": true}]}, ou null si vide. */
    private String serialiserChecklist(List<ClotureRequest.ChecklistItem> checklist) {
        if (checklist == null || checklist.isEmpty()) {
            return null;
        }
        List<Map<String, Object>> lignes = checklist.stream()
            .filter(Objects::nonNull)
            .map(item -> {
                Map<String, Object> ligne = new LinkedHashMap<>();
                ligne.put("libelle", item.getLibelle().trim());
                ligne.put("fait", item.isFait());
                return ligne;
            })
            .toList();
        try {
            return objectMapper.writeValueAsString(lignes);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException("Impossible d'enregistrer la checklist.", e);
        }
    }

    /** JSON de la colonne checklist_json → liste ; vide si absente ou illisible (la fiche doit s'ouvrir). */
    private List<InterventionDetailResponse.PointChecklist> lireChecklist(Intervention intervention) {
        String json = intervention.getChecklistJson();
        if (json == null || json.isBlank()) {
            return List.of();
        }
        try {
            return objectMapper.readValue(json, new TypeReference<>() { });
        } catch (JsonProcessingException e) {
            log.warn("Checklist illisible pour l'intervention id={}", intervention.getId(), e);
            return List.of();
        }
    }

    /** Regroupe les lignes d'une même pièce (ex : 2 lignes « filtre » de 1 → 1 ligne de 2). */
    private static Map<Integer, Integer> regrouperPieces(List<ClotureRequest.PieceConsommee> pieces) {
        Map<Integer, Integer> parPiece = new LinkedHashMap<>();
        if (pieces != null) {
            pieces.stream()
                .filter(Objects::nonNull)
                .forEach(p -> parPiece.merge(p.getPieceId(), p.getQuantite(), Integer::sum));
        }
        return parPiece;
    }

    /** Décode du base64 « brut » ou une data URI ({@code data:image/png;base64,...}). */
    private static byte[] decoderBase64(String valeur, String libelle) {
        if (valeur == null) {
            return new byte[0];
        }
        String donnees = valeur.trim();
        if (donnees.startsWith("data:")) {
            int virgule = donnees.indexOf(',');
            donnees = virgule >= 0 ? donnees.substring(virgule + 1) : "";
        }
        try {
            // Décodeur MIME : tolère les retours à la ligne éventuels
            return Base64.getMimeDecoder().decode(donnees);
        } catch (IllegalArgumentException e) {
            throw new BusinessException(libelle + " n'est pas une image base64 valide.");
        }
    }

    /** Type MIME d'après les premiers octets (signature de fichier), null si non reconnu. */
    private static String detecterTypeMime(byte[] o) {
        if (o.length >= 3 && (o[0] & 0xFF) == 0xFF && (o[1] & 0xFF) == 0xD8 && (o[2] & 0xFF) == 0xFF) {
            return "image/jpeg";
        }
        if (o.length >= 8 && (o[0] & 0xFF) == 0x89 && o[1] == 'P' && o[2] == 'N' && o[3] == 'G') {
            return "image/png";
        }
        if (o.length >= 12 && o[0] == 'R' && o[1] == 'I' && o[2] == 'F' && o[3] == 'F'
                && o[8] == 'W' && o[9] == 'E' && o[10] == 'B' && o[11] == 'P') {
            return "image/webp";
        }
        return null;
    }

    private static String enMo(int octets) {
        return String.format(Locale.FRANCE, "%.1f", octets / (1024.0 * 1024.0));
    }

    /**
     * Déduit le statut initial d'une intervention à partir des dates fournies.
     */
    private StatutIntervention deduireStatutInitial(InterventionRequest request) {
        if (request.getDateFin() != null) {
            return StatutIntervention.REALISE;
        }
        if (request.getDateDebut() != null) {
            return StatutIntervention.EN_COURS;
        }
        return StatutIntervention.A_FAIRE;
    }

    /**
     * Calcule et met à jour le temps de trajet depuis la dernière intervention du technicien.
     */
    private void mettreAJourTrajet(Intervention intervention) {
        // Pas de technicien ou pas de date de début prévue -> pas de calcul possible
        if (intervention.getTechnicien() == null || intervention.getDateDebut() == null) {
            intervention.setDistanceKm(null);
            intervention.setTempsTrajetMinutes(null);
            return;
        }

        List<Intervention> precedentes = interventionRepository.findPreviousInterventions(
            intervention.getTechnicien().getId(),
            intervention.getDateDebut(),
            intervention.getId()
        );

        if (!precedentes.isEmpty()) {
            Intervention precedente = precedentes.get(0);

            String gpsDepart = precedente.getEquipement().getSite().getCoordonneesGps();
            String gpsArrivee = intervention.getEquipement().getSite().getCoordonneesGps();

            TrajetInfo trajet = routingService.calculerTrajet(gpsDepart, gpsArrivee);
            intervention.setDistanceKm(trajet.getDistanceKm());
            intervention.setTempsTrajetMinutes(trajet.getDureeMinutes());
            log.info("Trajet calculé pour intervention id={} : {} km, {} min", intervention.getId(), trajet.getDistanceKm(), trajet.getDureeMinutes());
        } else {
            // Pas d'intervention précédente pour ce technicien avant cette date
            intervention.setDistanceKm(0);
            intervention.setTempsTrajetMinutes(0);
        }
    }



}
