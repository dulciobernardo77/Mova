package com.mova.social.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/**
 * A congratulation on somebody else's workout.
 *
 * <p>Stored per (session, user): kudos is a boolean the UI renders as a heart with a count, so the
 * pair being the primary key means a double tap cannot double-count.
 */
@Entity
@Table(name = "session_kudos")
@IdClass(KudosId.class)
public class SessionKudos {

    @Id
    @Column(name = "session_id", nullable = false)
    private UUID sessionId;

    @Id
    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected SessionKudos() {
        // for JPA
    }

    public SessionKudos(UUID sessionId, UUID userId, Instant createdAt) {
        this.sessionId = sessionId;
        this.userId = userId;
        this.createdAt = createdAt;
    }

    public UUID getSessionId() {
        return sessionId;
    }

    public UUID getUserId() {
        return userId;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
