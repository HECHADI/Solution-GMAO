package com.gmao.exception;

import jakarta.persistence.EntityNotFoundException;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

import java.util.HashMap;
import java.util.Map;

/**
 * Traduit les exceptions levées par les services en réponses JSON
 * `{ "message": "..." }` cohérentes — c'est le format que tout le frontend
 * (tous les hooks `useXxx.js`) et l'application mobile attendent.
 *
 * Sans ce handler, Spring Boot renvoie un 500 générique (ou un format
 * d'erreur par défaut différent selon le cas), et le client retombe sur
 * ses messages de secours ("réessaie plus tard"…) qui masquent la vraie
 * cause — d'où la confusion sur le login / mot de passe oublié.
 *
 * Chaque exception métier a son propre handler : sinon elle tombe dans le
 * filet générique {@link #handleGeneric} et son message est perdu
 * (c'était le cas de BusinessException et ResourceNotFoundException).
 */
@RestControllerAdvice
@Slf4j
public class GlobalExceptionHandler {

    @ExceptionHandler(BadCredentialsException.class)
    public ResponseEntity<Map<String, String>> handleBadCredentials(BadCredentialsException ex) {
        return reponse(HttpStatus.UNAUTHORIZED, ex.getMessage());
    }

    /** Token absent, expiré ou invalide sur une route qui a besoin de l'utilisateur connecté. */
    @ExceptionHandler(NonAuthentifieException.class)
    public ResponseEntity<Map<String, String>> handleNonAuthentifie(NonAuthentifieException ex) {
        return reponse(HttpStatus.UNAUTHORIZED, ex.getMessage());
    }

    @ExceptionHandler(AccessDeniedException.class)
    public ResponseEntity<Map<String, String>> handleAccessDenied(AccessDeniedException ex) {
        return reponse(HttpStatus.FORBIDDEN, "Action non autorisée pour ce rôle.");
    }

    /** Utilisateur connecté mais sans droit sur cette ressource précise (message détaillé). */
    @ExceptionHandler(AccesInterditException.class)
    public ResponseEntity<Map<String, String>> handleAccesInterdit(AccesInterditException ex) {
        return reponse(HttpStatus.FORBIDDEN, ex.getMessage());
    }

    @ExceptionHandler(EntityNotFoundException.class)
    public ResponseEntity<Map<String, String>> handleEntityNotFound(EntityNotFoundException ex) {
        return reponse(HttpStatus.NOT_FOUND, ex.getMessage());
    }

    /** Ressource métier introuvable (intervention, équipement, technicien…). */
    @ExceptionHandler(ResourceNotFoundException.class)
    public ResponseEntity<Map<String, String>> handleResourceNotFound(ResourceNotFoundException ex) {
        return reponse(HttpStatus.NOT_FOUND, ex.getMessage());
    }

    /** Règle métier violée (intervention déjà clôturée, dates incohérentes…). */
    @ExceptionHandler(BusinessException.class)
    public ResponseEntity<Map<String, String>> handleBusiness(BusinessException ex) {
        return reponse(HttpStatus.BAD_REQUEST, ex.getMessage());
    }

    /**
     * Utilisée dans nos services pour les conflits métier (email déjà pris,
     * suppression bloquée par des données liées, token de réinitialisation
     * invalide/expiré...).
     */
    @ExceptionHandler(IllegalStateException.class)
    public ResponseEntity<Map<String, String>> handleIllegalState(IllegalStateException ex) {
        return reponse(HttpStatus.CONFLICT, ex.getMessage());
    }

    @ExceptionHandler(IllegalArgumentException.class)
    public ResponseEntity<Map<String, String>> handleIllegalArgument(IllegalArgumentException ex) {
        return reponse(HttpStatus.BAD_REQUEST, ex.getMessage());
    }

    /** Erreurs de validation des DTOs (@Valid / @NotBlank / @Email...). */
    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<Map<String, String>> handleValidation(MethodArgumentNotValidException ex) {
        String message = ex.getBindingResult().getFieldErrors().stream()
                .findFirst()
                .map(err -> err.getDefaultMessage())
                .orElse("Données invalides.");
        return reponse(HttpStatus.BAD_REQUEST, message);
    }

    /** Corps JSON illisible ou champ du mauvais type (ex : texte à la place d'un nombre). */
    @ExceptionHandler(HttpMessageNotReadableException.class)
    public ResponseEntity<Map<String, String>> handleNonLisible(HttpMessageNotReadableException ex) {
        log.warn("Corps de requête illisible : {}", ex.getMessage());
        return reponse(HttpStatus.BAD_REQUEST,
                "Requête invalide : le corps JSON est mal formé ou un champ a un type incorrect.");
    }

    /** Paramètre d'URL du mauvais type (ex : /api/interventions/abc). */
    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    public ResponseEntity<Map<String, String>> handleTypeParametre(MethodArgumentTypeMismatchException ex) {
        return reponse(HttpStatus.BAD_REQUEST,
                "Valeur invalide pour le paramètre « " + ex.getName() + " ».");
    }

    /** URL inconnue (ex : préfixe /api oublié côté client). */
    @ExceptionHandler(NoResourceFoundException.class)
    public ResponseEntity<Map<String, String>> handleUrlInconnue(NoResourceFoundException ex) {
        return reponse(HttpStatus.NOT_FOUND, "Adresse inconnue : /" + ex.getResourcePath());
    }

    @ExceptionHandler(HttpRequestMethodNotSupportedException.class)
    public ResponseEntity<Map<String, String>> handleMethode(HttpRequestMethodNotSupportedException ex) {
        return reponse(HttpStatus.METHOD_NOT_ALLOWED,
                "Méthode " + ex.getMethod() + " non autorisée sur cette adresse.");
    }

    /** Contrainte de base de données violée (clé étrangère, CHECK, unicité…). */
    @ExceptionHandler(DataIntegrityViolationException.class)
    public ResponseEntity<Map<String, String>> handleIntegrite(DataIntegrityViolationException ex) {
        log.error("Contrainte de base de données violée", ex);
        return reponse(HttpStatus.CONFLICT,
                "Enregistrement impossible : les données ne respectent pas une contrainte de la base.");
    }

    /** Filet de sécurité : n'importe quelle autre exception non prévue. */
    @ExceptionHandler(Exception.class)
    public ResponseEntity<Map<String, String>> handleGeneric(Exception ex) {
        log.error("Erreur non gérée", ex);
        return reponse(HttpStatus.INTERNAL_SERVER_ERROR, "Une erreur inattendue est survenue.");
    }

    private ResponseEntity<Map<String, String>> reponse(HttpStatus statut, String message) {
        Map<String, String> body = new HashMap<>();
        body.put("message", message);
        return ResponseEntity.status(statut).body(body);
    }
}
