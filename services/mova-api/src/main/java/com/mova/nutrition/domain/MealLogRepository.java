package com.mova.nutrition.domain;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface MealLogRepository extends JpaRepository<MealLog, UUID> {

    /** Idempotency check: the device retries with the same client id after a dropped connection. */
    Optional<MealLog> findByUserIdAndClientId(UUID userId, UUID clientId);

    Optional<MealLog> findByIdAndUserId(UUID id, UUID userId);

    /** Whole history of an account, used by the data export required by Lei 22/11. */
    @EntityGraph(attributePaths = "items")
    List<MealLog> findAllByUserIdOrderByLoggedAtAsc(UUID userId);

    @EntityGraph(attributePaths = "items")
    @Query("""
            select l from MealLog l
            where l.userId = :userId
              and l.loggedAt >= :from
              and l.loggedAt < :to
            order by l.loggedAt asc
            """)
    List<MealLog> findDay(@Param("userId") UUID userId, @Param("from") Instant from, @Param("to") Instant to);
}
