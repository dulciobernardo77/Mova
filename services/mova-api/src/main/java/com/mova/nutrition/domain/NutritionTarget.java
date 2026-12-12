package com.mova.nutrition.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/**
 * A daily macro goal, versioned by {@code effectiveFrom}: changing the goal today must not rewrite
 * last month's compliance numbers.
 */
@Entity
@Table(name = "nutrition_targets")
public class NutritionTarget {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    /** DEFAULT | MANUAL | PLAN (generated, later). */
    @Column(nullable = false, length = 30)
    private String strategy;

    @Column(nullable = false)
    private int kcal;

    @Column(name = "protein_g", nullable = false)
    private int proteinG;

    @Column(name = "carbs_g", nullable = false)
    private int carbsG;

    @Column(name = "fat_g", nullable = false)
    private int fatG;

    @Column(name = "effective_from", nullable = false)
    private LocalDate effectiveFrom;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected NutritionTarget() {
        // for JPA
    }

    public NutritionTarget(UUID id, UUID userId, String strategy, int kcal, int proteinG, int carbsG, int fatG,
                           LocalDate effectiveFrom) {
        this.id = id;
        this.userId = userId;
        this.strategy = strategy;
        this.kcal = kcal;
        this.proteinG = proteinG;
        this.carbsG = carbsG;
        this.fatG = fatG;
        this.effectiveFrom = effectiveFrom;
        this.createdAt = Instant.now();
    }

    public void revise(int kcal, int proteinG, int carbsG, int fatG, String strategy) {
        this.kcal = kcal;
        this.proteinG = proteinG;
        this.carbsG = carbsG;
        this.fatG = fatG;
        this.strategy = strategy;
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public String getStrategy() {
        return strategy;
    }

    public int getKcal() {
        return kcal;
    }

    public int getProteinG() {
        return proteinG;
    }

    public int getCarbsG() {
        return carbsG;
    }

    public int getFatG() {
        return fatG;
    }

    public LocalDate getEffectiveFrom() {
        return effectiveFrom;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
