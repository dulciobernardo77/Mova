package com.mova.identity.domain;

import com.mova.core.util.Uuids;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/**
 * Rotating refresh token. Only the SHA-256 hash is stored, and each token is single-use:
 * when it is exchanged a new one is issued and the old row is revoked. Presenting an
 * already-revoked token is treated as theft and revokes the whole session family.
 */
@Entity
@Table(name = "refresh_tokens")
public class RefreshToken {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "token_hash", nullable = false, length = 64)
    private String tokenHash;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "revoked_at")
    private Instant revokedAt;

    @Column(name = "replaced_by")
    private UUID replacedBy;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected RefreshToken() {
        // for JPA
    }

    private RefreshToken(UUID userId, String tokenHash, Instant expiresAt, Instant now) {
        this.id = Uuids.v7();
        this.userId = userId;
        this.tokenHash = tokenHash;
        this.expiresAt = expiresAt;
        this.createdAt = now;
    }

    public static RefreshToken issue(UUID userId, String tokenHash, Instant expiresAt, Instant now) {
        return new RefreshToken(userId, tokenHash, expiresAt, now);
    }

    public void revoke(Instant now, UUID replacementId) {
        if (this.revokedAt == null) {
            this.revokedAt = now;
            this.replacedBy = replacementId;
        }
    }

    public boolean isUsableAt(Instant now) {
        return revokedAt == null && expiresAt.isAfter(now);
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public Instant getRevokedAt() {
        return revokedAt;
    }

    public UUID getReplacedBy() {
        return replacedBy;
    }
}
