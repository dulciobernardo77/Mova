package com.mova.nutrition.domain;

import com.mova.core.error.ApiException;
import java.util.Locale;

/** Meals a diary entry can belong to. Kept small on purpose: four buckets cover how people log. */
public enum MealType {
    BREAKFAST,
    LUNCH,
    DINNER,
    SNACK;

    public static MealType from(String raw) {
        if (raw == null || raw.isBlank()) {
            throw ApiException.badRequest("invalid_meal_type", "mealType is required");
        }
        try {
            return MealType.valueOf(raw.trim().toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException ex) {
            throw ApiException.badRequest("invalid_meal_type", "Unknown meal type: " + raw);
        }
    }
}
