package com.gmao.service;

import com.gmao.dto.AssignationRequest;
import com.gmao.dto.ClotureRequest;
import com.gmao.dto.DatesMajRequest;
import com.gmao.dto.InterventionDetailResponse;
import com.gmao.dto.InterventionRequest;
import com.gmao.dto.InterventionResponse;
import com.gmao.entity.StatutIntervention;

import java.util.List;

/**
 * Contrat du service métier pour la gestion des interventions.
 */
public interface InterventionService {

    /** Crée une nouvelle intervention. */
    InterventionResponse creer(InterventionRequest request);

    /** Retourne toutes les interventions. */
    List<InterventionResponse> listerTout();

    /** Retourne une intervention par son identifiant. */
    InterventionResponse trouverParId(Integer id);

    /**
     * Fiche complète d'une intervention (données de clôture, pièces utilisées,
     * historique de l'équipement), pour le technicien assigné ou un manager.
     *
     * @param emailUtilisateur Email du compte connecté (issu du token)
     */
    InterventionDetailResponse consulterDetail(Integer id, String emailUtilisateur);

    /** Retourne les interventions d'un équipement donné. */
    List<InterventionResponse> listerParEquipement(Integer equipementId);

    /** Retourne les interventions assignées à un technicien. */
    List<InterventionResponse> listerParTechnicien(Integer technicienId);

    /** Retourne les interventions non encore assignées. */
    List<InterventionResponse> listerNonAssignees();

    /**
     * Assigne un technicien à une intervention existante.
     * Vérifie que l'utilisateur a bien le rôle TECHNICIEN.
     */
    InterventionResponse assignerTechnicien(Integer interventionId, AssignationRequest request);

    /**
     * Met à jour les dates (début, fin) et/ou la durée estimée d'une intervention.
     * Met automatiquement à jour le statut selon la logique métier :
     * <ul>
     *   <li>dateDebut renseignée → passe en EN_COURS si A_FAIRE</li>
     *   <li>dateFin renseignée   → passe en REALISE</li>
     * </ul>
     */
    InterventionResponse mettreAJourDates(Integer interventionId, DatesMajRequest request);

    /** Met à jour manuellement le statut d'une intervention. */
    InterventionResponse mettreAJourStatut(Integer interventionId, StatutIntervention statut);

    /**
     * Démarre une intervention depuis le mobile : A_FAIRE → EN_COURS uniquement,
     * par le technicien assigné. Ne modifie pas la date de début planifiée.
     *
     * @param emailUtilisateur email de l'utilisateur connecté (issu du token)
     */
    InterventionResponse demarrer(Integer interventionId, String emailUtilisateur);

    /**
     * Clôture une intervention depuis le mobile, en une seule transaction :
     * compte rendu, signature, checklist, photos, pièces consommées (avec
     * décrément du stock véhicule), passage à REALISE. Si une étape échoue,
     * rien n'est enregistré.
     *
     * @param emailUtilisateur email de l'utilisateur connecté (issu du token)
     */
    InterventionResponse cloturer(Integer interventionId, ClotureRequest request, String emailUtilisateur);

    /**
     * Supprime une intervention.
     */
    void supprimer(Integer id);
}
