package com.mova.nutrition.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import java.util.UUID;

/**
 * A glass of water. Idempotent like meals, so the offline queue can replay it safely; the unique
 * index is declared here as well as in the migration so the in-memory test schema enforces it too.
 */
@Entity
@Table(name = "water_logs",
        uniqueConstraints = @UniqueConstraint(name = "ux_water_logs_client",
                columnNames = {"user_id", "client_id"}))
public class WaterLog {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "amount_ml", nullable = false)
    private int amountMl;

    @Column(name = "logged_at", nullable = false)
    private Instant loggedAt;

    @Column(name = "client_id", nullable = false)
    private UUID clientId;

    protected WaterLog() {
        // for JPA
    }

    public WaterLog(UUID id, UUID userId, int amountMl, Instant loggedAt, UUID clientId) {
        this.id = id;
        this.userId = userId;
        this.amountMl = amountMl;
        this.loggedAt = loggedAt;
        this.clientId = clientId;
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public int getAmountMl() {
        return amountMl;
    }

    public Instant getLoggedAt() {
        return loggedAt;
    }

    public UUID getClientId() {
        return clientId;
    }
}
