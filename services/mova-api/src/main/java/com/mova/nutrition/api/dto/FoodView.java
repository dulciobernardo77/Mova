package com.mova.nutrition.api.dto;

import java.util.List;
import java.util.UUID;

public record FoodView(
        UUID id,
        String name,
        String category,
        String region,
        boolean verified,
        double confidence,
        Macros per100g,
        ServingView defaultServing,
        List<ServingView> servings) {

    public record Macros(double kcal, double proteinG, double carbsG, double fatG, Double fiberG) {
    }

    public record ServingView(String label, double grams) {
    }
}
