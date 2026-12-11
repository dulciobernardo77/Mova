package com.mova.nutrition.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

/**
 * A household portion for a food ("1 concha", "1 prato raso", "1 unidade média").
 * This is the layer that makes logging realistic outside of kitchen-scale households.
 */
@Entity
@Table(name = "food_servings")
public class FoodServing {

    @Id
    private UUID id;

    @Column(name = "food_id", nullable = false)
    private UUID foodId;

    @Column(nullable = false, length = 60)
    private String label;

    @Column(nullable = false)
    private double grams;

    @Column(name = "is_default", nullable = false)
    private boolean defaultServing;

    protected FoodServing() {
        // for JPA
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

    public boolean isDefaultServing() {
        return defaultServing;
    }
}
