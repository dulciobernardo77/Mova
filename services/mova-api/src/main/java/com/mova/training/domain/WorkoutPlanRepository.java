package com.mova.training.domain;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface WorkoutPlanRepository extends JpaRepository<WorkoutPlan, UUID> {

    /**
     * The catalogue of plans the user can adopt. Only the days are fetched here: exercises load
     * batched on first touch (see {@link WorkoutPlanDay}), because Hibernate cannot join two bags
     * in the same query.
     */
    @EntityGraph(attributePaths = {"days"})
    @Query("""
            select p from WorkoutPlan p
            where p.template = true
            order by p.level asc, p.title asc
            """)
    List<WorkoutPlan> findTemplates();

    /** One plan with its days; exercises load batched, inside the service transaction. */
    @EntityGraph(attributePaths = {"days"})
    @Query("select p from WorkoutPlan p where p.id = :id")
    Optional<WorkoutPlan> findDetailed(@Param("id") UUID id);

    /**
     * The plan the user is following: the most recently adopted private copy. A list instead of a
     * single result: a fetch join over a collection cannot be combined with a row limit.
     */
    @EntityGraph(attributePaths = {"days"})
    @Query("""
            select p from WorkoutPlan p
            where p.ownerId = :userId and p.template = false
            order by p.createdAt desc
            """)
    List<WorkoutPlan> findOwned(@Param("userId") UUID userId);

    /** Adopting the same template twice returns the copy that already exists. */
    Optional<WorkoutPlan> findFirstByOwnerIdAndTitleAndTemplateFalse(UUID ownerId, String title);
}
