package com.mova.nutrition.domain;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface NutritionTargetRepository extends JpaRepository<NutritionTarget, UUID> {

    /** The goal in force on a given day: the newest revision that already applied. */
    Optional<NutritionTarget> findFirstByUserIdAndEffectiveFromLessThanEqualOrderByEffectiveFromDesc(
            UUID userId, LocalDate date);

    Optional<NutritionTarget> findByUserIdAndEffectiveFrom(UUID userId, LocalDate effectiveFrom);

    List<NutritionTarget> findAllByUserIdOrderByEffectiveFromAsc(UUID userId);
}
