package com.gmao.service.repository;

import com.gmao.entity.StockVehicule;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface StockVehiculeRepository extends JpaRepository<StockVehicule, Integer> {

    List<StockVehicule> findByTechnicienId(Integer technicienId);

    Optional<StockVehicule> findByTechnicienIdAndPieceId(Integer technicienId, Integer pieceId);

    /**
     * Verrouille la ligne de stock (SELECT ... FOR UPDATE) jusqu'à la fin de la
     * transaction et renvoie la quantité réellement en base à cet instant.
     * Évite que deux consommations simultanées partent de la même quantité.
     * Vide si le technicien n'a encore jamais eu cette pièce.
     */
    @Query(value = "SELECT quantite FROM stockvehicule WHERE technicien_id = :technicienId AND piece_id = :pieceId FOR UPDATE",
           nativeQuery = true)
    Optional<Integer> verrouillerQuantite(@Param("technicienId") Integer technicienId,
                                          @Param("pieceId") Integer pieceId);
}
