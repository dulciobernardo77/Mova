package com.mova.identity.domain;

import com.mova.core.util.Uuids;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/**
 * Account aggregate. Credentials are deliberately kept on this row: there is exactly one
 * way to authenticate today (email + password), and separating them buys nothing yet.
 */
@Entity
@Table(name = "users")
public class User {

    @Id
    private UUID id;

    @Column(nullable = false, length = 320)
    private String email;

    @Column(name = "password_hash", nullable = false, length = 100)
    private String passwordHash;

    @Column(name = "phone_e164", length = 20)
    private String phoneE164;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private UserStatus status;

    @Column(nullable = false, length = 10)
    private String locale;

    @Column(nullable = false, length = 2)
    private String region;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @Column(name = "deleted_at")
    private Instant deletedAt;

    protected User() {
        // for JPA
    }

    private User(UUID id, String email, String passwordHash, String phoneE164,
                 String locale, String region, Instant now) {
        this.id = id;
        this.email = email;
        this.passwordHash = passwordHash;
        this.phoneE164 = phoneE164;
        this.locale = locale;
        this.region = region;
        this.status = UserStatus.ACTIVE;
        this.createdAt = now;
        this.updatedAt = now;
    }

    /**
     * The email must already be lower-cased and trimmed by the caller so that the unique
     * index and the login lookup agree.
     */
    public static User register(String email, String passwordHash, String phoneE164,
                                String locale, String region, Instant now) {
        return new User(Uuids.v7(), email, passwordHash, phoneE164, locale, region, now);
    }

    public void changePassword(String newPasswordHash, Instant now) {
        this.passwordHash = newPasswordHash;
        this.updatedAt = now;
    }

    public void suspend(Instant now) {
        this.status = UserStatus.SUSPENDED;
        this.updatedAt = now;
    }

    public void softDelete(Instant now) {
        this.status = UserStatus.DELETED;
        this.deletedAt = now;
        this.updatedAt = now;
    }

    public boolean isActive() {
        return status == UserStatus.ACTIVE && deletedAt == null;
    }

    public UUID getId() {
        return id;
    }

    public String getEmail() {
        return email;
    }

    public String getPasswordHash() {
        return passwordHash;
    }

    public String getPhoneE164() {
        return phoneE164;
    }

    public UserStatus getStatus() {
        return status;
    }

    public String getLocale() {
        return locale;
    }

    public String getRegion() {
        return region;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
