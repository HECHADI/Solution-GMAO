package com.gmao.event;

import com.gmao.entity.Intervention;
import com.gmao.service.EmailService;
import com.gmao.service.PdfReportService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

/**
 * Listener asynchrone écoutant les clôtures d'intervention.
 * Évite de bloquer la réponse HTTP pendant la génération du PDF et l'envoi d'email.
 *
 * <p>Déclenché seulement APRÈS le commit de la transaction de clôture : si la
 * clôture échoue et est annulée (pièce introuvable, contrainte de base…),
 * aucun rapport n'est généré ni envoyé au client. {@code fallbackExecution}
 * garde le déclenchement si l'événement est un jour publié hors transaction.</p>
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class InterventionRealiseeListener {

    private final PdfReportService pdfReportService;
    private final EmailService emailService;

    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    @Async // Permet l'exécution dans un thread séparé (nécessite @EnableAsync sur la classe principale)
    public void handleInterventionRealisee(InterventionRealiseeEvent event) {
        Intervention intervention = event.getIntervention();
        log.info("Événement reçu : Clôture de l'intervention ID={}. Lancement des tâches post-clôture...", intervention.getId());

        try {
            // 1. Génération du PDF
            byte[] pdfData = pdfReportService.genererRapportPdf(intervention);

            // 2. Envoi de l'email au client
            emailService.envoyerRapportClient(intervention, pdfData);

        } catch (Exception e) {
            log.error("Échec lors du traitement post-clôture de l'intervention {}", intervention.getId(), e);
            // En production, on pourrait sauvegarder cet échec dans une table pour un système de "Retry" automatique.
        }
    }
}
