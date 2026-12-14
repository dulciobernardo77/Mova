package com.mova.social.domain;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface SessionKudosRepository extends JpaRepository<SessionKudos, KudosId> {

    boolean existsBySessionIdAndUserId(UUID sessionId, UUID userId);

    long deleteBySessionIdAndUserId(UUID sessionId, UUID userId);

    long countBySessionId(UUID sessionId);

    /** The kudos the reader gave inside one page of the feed. */
    List<SessionKudos> findByUserIdAndSessionIdIn(UUID userId, Collection<UUID> sessionIds);

    /** Counts for a whole page in one query: (sessionId, count). */
    @Query("""
            select k.sessionId, count(k)
            from SessionKudos k
            where k.sessionId in :sessionIds
            group by k.sessionId
            """)
    List<Object[]> countBySessionIds(@Param("sessionIds") Collection<UUID> sessionIds);
}
