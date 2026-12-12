package com.mova.nutrition.domain;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * One meal the user ate, with its items.
 *
 * <p>{@code clientId} is generated on the device: the unique index on (user_id, client_id) makes
 * the write idempotent, so a retry after a dropped connection cannot double-count calories.
 */
@Entity
@Table(name = "meal_logs",
        uniqueConstraints = @UniqueConstraint(name = "ux_meal_logs_client",
                columnNames = {"user_id", "client_id"}))
public class MealLog {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    @Column(name = "logged_at", nullable = false)
    private Instant loggedAt;

    @Enumerated(EnumType.STRING)
    @Column(name = "meal_type", nullable = false, length = 20)
    private MealType mealType;

    @Column(nullable = false, length = 20)
    private String source;

    @Column(name = "photo_media_id")
    private UUID photoMediaId;

    @Column(name = "client_id", nullable = false)
    private UUID clientId;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @OneToMany(mappedBy = "mealLog", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.LAZY)
    private List<MealLogItem> items = new ArrayList<>();

    protected MealLog() {
        // for JPA
    }

    public MealLog(UUID id, UUID userId, Instant loggedAt, MealType mealType, String source, UUID clientId) {
        this.id = id;
        this.userId = userId;
        this.loggedAt = loggedAt;
        this.mealType = mealType;
        this.source = source == null || source.isBlank() ? "MANUAL" : source.trim();
        this.clientId = clientId;
        this.createdAt = Instant.now();
    }

    public void addItem(MealLogItem item) {
        item.attachTo(this);
        items.add(item);
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public Instant getLoggedAt() {
        return loggedAt;
    }

    public MealType getMealType() {
        return mealType;
    }

    public String getSource() {
        return source;
    }

    public UUID getPhotoMediaId() {
        return photoMediaId;
    }

    public UUID getClientId() {
        return clientId;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public List<MealLogItem> getItems() {
        return items;
    }
}
