package com.mova.training.domain;

import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface WorkoutPlanDayRepository extends JpaRepository<WorkoutPlanDay, UUID> {

    /**
     * Ownership check for a {@code planDayId} arriving with a logged session. The path
     * {@code Plan_OwnerId} resolves to {@code day.plan.ownerId} through the association.
     */
    boolean existsByIdAndPlanOwnerId(UUID id, UUID ownerId);
}
