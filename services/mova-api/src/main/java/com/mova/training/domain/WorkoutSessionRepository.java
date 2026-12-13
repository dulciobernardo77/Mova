package com.mova.training.domain;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface WorkoutSessionRepository extends JpaRepository<WorkoutSession, UUID> {

    /** Idempotency check: the device retries with the same client id after a dropped connection. */
    Optional<WorkoutSession> findByUserIdAndClientId(UUID userId, UUID clientId);

    /** One day of history, used by the training screen; sets are fetched in the same query. */
    @EntityGraph(attributePaths = "sets")
    @Query("""
            select s from WorkoutSession s
            where s.userId = :userId
              and s.startedAt >= :from
              and s.startedAt < :to
            order by s.startedAt asc
            """)
    List<WorkoutSession> findDay(@Param("userId") UUID userId, @Param("from") Instant from,
                                 @Param("to") Instant to);

    /**
     * How many workouts the user logged since a plan was adopted: the plan rotation advances one
     * day per session, so a weekend of training moves it forward without waiting for Monday.
     */
    long countByUserIdAndStartedAtGreaterThanEqual(UUID userId, Instant since);
}
