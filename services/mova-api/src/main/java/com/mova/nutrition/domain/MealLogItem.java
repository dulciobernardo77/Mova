package com.mova.nutrition.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/**
 * One line of a meal.
 *
 * <p>The macros are a snapshot computed at logging time, not a join: the catalogue can be
 * re-curated (a wrong kcal is fixed, a portion label changes) without rewriting what the user
 * already ate. {@code label} keeps the name as it was shown, so history stays readable even if the
 * food is later merged or removed.
 */
@Entity
@Table(name = "meal_log_items")
public class MealLogItem {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "meal_log_id", nullable = false)
    private MealLog mealLog;

    /** Null when the item is free text (an AI proposal the user typed in). */
    @Column(name = "food_id")
    private UUID foodId;

    @Column(name = "raw_label", length = 160)
    private String label;

    @Column(nullable = false)
    private double grams;

    @Column(nullable = false)
    private double kcal;

    @Column(name = "kcal_min")
    private Double kcalMin;

    @Column(name = "kcal_max")
    private Double kcalMax;

    @Column(name = "protein_g", nullable = false)
    private double proteinG;

    @Column(name = "carbs_g", nullable = false)
    private double carbsG;

    @Column(name = "fat_g", nullable = false)
    private double fatG;

    @Column
    private Double confidence;

    @Column(name = "user_corrected", nullable = false)
    private boolean userCorrected;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected MealLogItem() {
        // for JPA
    }

    public MealLogItem(UUID id, UUID foodId, String label, double grams, double kcal, double proteinG,
                       double carbsG, double fatG, Double confidence) {
        this.id = id;
        this.foodId = foodId;
        this.label = label;
        this.grams = grams;
        this.kcal = kcal;
        this.proteinG = proteinG;
        this.carbsG = carbsG;
        this.fatG = fatG;
        this.confidence = confidence;
        this.createdAt = Instant.now();
    }

    void attachTo(MealLog mealLog) {
        this.mealLog = mealLog;
    }

    /** Carries the AI uncertainty range, so the UI can show "620–780 kcal" instead of a false exact. */
    public void withKcalRange(Double kcalMin, Double kcalMax) {
        this.kcalMin = kcalMin;
        this.kcalMax = kcalMax;
    }

    public UUID getId() {
        return id;
    }

    public UUID getFoodId() {
        return foodId;
    }

    public String getLabel() {
        return label;
    }

    public double getGrams() {
        return grams;
    }

    public double getKcal() {
        return kcal;
    }

    public Double getKcalMin() {
        return kcalMin;
    }

    public Double getKcalMax() {
        return kcalMax;
    }

    public double getProteinG() {
        return proteinG;
    }

    public double getCarbsG() {
        return carbsG;
    }

    public double getFatG() {
        return fatG;
    }

    public Double getConfidence() {
        return confidence;
    }

    public boolean isUserCorrected() {
        return userCorrected;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
