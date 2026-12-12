package com.mova.nutrition.domain;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface WaterLogRepository extends JpaRepository<WaterLog, UUID> {

    Optional<WaterLog> findByUserIdAndClientId(UUID userId, UUID clientId);

    List<WaterLog> findAllByUserIdOrderByLoggedAtAsc(UUID userId);

    @Query("""
            select coalesce(sum(w.amountMl), 0) from WaterLog w
            where w.userId = :userId
              and w.loggedAt >= :from
              and w.loggedAt < :to
            """)
    long sumMl(@Param("userId") UUID userId, @Param("from") Instant from, @Param("to") Instant to);
}
