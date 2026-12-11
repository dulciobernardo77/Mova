package com.mova.nutrition.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

/**
 * A reference food with its nutritional composition per 100 g.
 *
 * <p>Values are stored per 100 g because that is what composition tables publish; portions are
 * handled by {@link FoodServing}, which is what makes African dishes practical to log
 * ("1 concha de funge" instead of "180 g").
 */
@Entity
@Table(name = "food_items")
public class FoodItem {

    @Id
    private UUID id;

    @Column(nullable = false, length = 120)
    private String name;

    /** Lower-case, accent-free name used for search ("feijao de oleo de palma"). */
    @Column(name = "name_normalized", nullable = false, length = 120)
    private String nameNormalized;

    @Column(nullable = false, length = 40)
    private String category;

    @Column(nullable = false, length = 10)
    private String locale;

    @Column(nullable = false, length = 10)
    private String region;

    @Column(name = "kcal_100g", nullable = false)
    private double kcalPer100g;

    @Column(name = "protein_g_100g", nullable = false)
    private double proteinPer100g;

    @Column(name = "carbs_g_100g", nullable = false)
    private double carbsPer100g;

    @Column(name = "fat_g_100g", nullable = false)
    private double fatPer100g;

    @Column(name = "fiber_g_100g")
    private Double fiberPer100g;

    @Column(nullable = false, length = 20)
    private String source;

    @Column(nullable = false)
    private boolean verified;

    /** 0..1 confidence in the composition data itself (not in a portion estimate). */
    @Column(nullable = false)
    private double confidence;

    protected FoodItem() {
        // for JPA
    }

    public UUID getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public String getNameNormalized() {
        return nameNormalized;
    }

    public String getCategory() {
        return category;
    }

    public String getLocale() {
        return locale;
    }

    public String getRegion() {
        return region;
    }

    public double getKcalPer100g() {
        return kcalPer100g;
    }

    public double getProteinPer100g() {
        return proteinPer100g;
    }

    public double getCarbsPer100g() {
        return carbsPer100g;
    }

    public double getFatPer100g() {
        return fatPer100g;
    }

    public Double getFiberPer100g() {
        return fiberPer100g;
    }

    public String getSource() {
        return source;
    }

    public boolean isVerified() {
        return verified;
    }

    public double getConfidence() {
        return confidence;
    }
}
