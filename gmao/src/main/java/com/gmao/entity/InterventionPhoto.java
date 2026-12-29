package com.gmao.entity;

import jakarta.persistence.*;
import lombok.*;
import org.hibernate.annotations.OnDelete;
import org.hibernate.annotations.OnDeleteAction;
import org.springframework.data.annotation.CreatedDate;
import org.springframework.data.jpa.domain.support.AuditingEntityListener;

import java.time.LocalDateTime;

/**
 * Photo prise par le technicien au moment de la clôture d'une intervention
 * (5 maximum par intervention, compressées côté mobile à ~1280 px).
 *
 * <p>Le contenu binaire est stocké en LONGBLOB (table {@code InterventionPhoto},
 * voir gmao-db/sql/patch_mobile_cloture.sql). Les photos sont supprimées
 * automatiquement avec leur intervention (ON DELETE CASCADE).</p>
 */
@Entity
@Table(
    name = "interventionphoto",
    indexes = @Index(name = "idx_photo_intervention_id", columnList = "intervention_id")
)
@EntityListeners(AuditingEntityListener.class)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
@ToString(exclude = {"intervention", "contenu"})
public class InterventionPhoto {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Integer id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(
        name = "intervention_id",
        nullable = false,
        foreignKey = @ForeignKey(name = "fk_photo_intervention")
    )
    @OnDelete(action = OnDeleteAction.CASCADE)
    private Intervention intervention;

    /** Image décodée (JPEG, PNG ou WEBP). */
    @Lob
    @Column(name = "contenu", nullable = false, columnDefinition = "LONGBLOB")
    private byte[] contenu;

    /** Type MIME détecté à partir des octets (image/jpeg, image/png, image/webp). */
    @Column(name = "type_mime", nullable = false, length = 50)
    private String typeMime;

    @Column(name = "taille_octets", nullable = false)
    private Integer tailleOctets;

    @CreatedDate
    @Column(name = "created_at", nullable = false, updatable = false)
    private LocalDateTime createdAt;
}
