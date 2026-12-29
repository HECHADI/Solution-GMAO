package com.gmao.service.repository; // 💡 Ajuste le package selon l'emplacement de tes autres repositories

import com.gmao.dto.InterventionDetailResponse;
import com.gmao.entity.PieceUtilisee;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface PieceUtiliseeRepository extends JpaRepository<PieceUtilisee, Integer> {
    // 🟢 Permet au service de facturation de retrouver tout ce qui a été consommé sur l'intervention
    List<PieceUtilisee> findByInterventionId(Integer interventionId);

    /** Pièces utilisées, sans les prix (fiche mobile du technicien). */
    @Query("""
        SELECT new com.gmao.dto.InterventionDetailResponse$Piece(p.id, p.reference, p.nom, pu.quantite)
        FROM PieceUtilisee pu
        JOIN pu.pieceDetachee p
        WHERE pu.intervention.id = :interventionId
        ORDER BY p.nom
        """)
    List<InterventionDetailResponse.Piece> findPiecesPourFiche(@Param("interventionId") Integer interventionId);
}