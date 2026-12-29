package com.gmao.exception;

/**
 * Levée quand l'utilisateur est bien connecté mais n'a pas le droit d'agir sur
 * cette ressource (ex : clôturer une intervention assignée à un autre technicien).
 *
 * <p>Traduite en 403 {@code {"message": "..."}} par {@link GlobalExceptionHandler},
 * avec le message précis de l'exception (contrairement à
 * {@code AccessDeniedException}, qui renvoie un message générique).</p>
 */
public class AccesInterditException extends RuntimeException {

    public AccesInterditException(String message) {
        super(message);
    }
}
