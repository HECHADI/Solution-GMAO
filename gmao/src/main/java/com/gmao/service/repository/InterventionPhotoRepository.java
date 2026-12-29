package com.gmao.service.repository;

import com.gmao.entity.InterventionPhoto;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

/**
 * Accès aux photos de clôture des interventions.
 */
@Repository
public interface InterventionPhotoRepository extends JpaRepository<InterventionPhoto, Integer> {

    long countByInterventionId(Integer interventionId);
}
