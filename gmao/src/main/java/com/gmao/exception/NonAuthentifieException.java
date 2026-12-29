package com.gmao.exception;

/**
 * Levée quand une route a besoin de l'utilisateur connecté mais que la requête
 * n'a pas de token valide (absent, expiré ou invalide).
 *
 * <p>Traduite en 401 {@code {"message": "..."}} par {@link GlobalExceptionHandler} :
 * l'application mobile et le web interprètent ce 401 comme une session expirée
 * et renvoient l'utilisateur vers l'écran de connexion.</p>
 */
public class NonAuthentifieException extends RuntimeException {

    public static final String MESSAGE_PAR_DEFAUT = "Session expirée. Veuillez vous reconnecter.";

    public NonAuthentifieException() {
        super(MESSAGE_PAR_DEFAUT);
    }

    public NonAuthentifieException(String message) {
        super(message);
    }
}
