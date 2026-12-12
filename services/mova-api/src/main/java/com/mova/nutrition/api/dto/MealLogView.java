package com.mova.nutrition.api.dto;

import com.mova.nutrition.domain.MealLog;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * A logged meal. {@code kcalMin}/{@code kcalMax} are present when the item came from an AI
 * estimate, so the client can render a range instead of a false exact number.
 */
public record MealLogView(
        UUID id,
        Instant loggedAt,
        String mealType,
        String source,
        List<ItemView> items) {

    public static MealLogView from(MealLog log) {
        return new MealLogView(
                log.getId(),
                log.getLoggedAt(),
                log.getMealType().name(),
                log.getSource(),
                log.getItems().stream()
                        .map(item -> new ItemView(
                                item.getId(),
                                item.getFoodId(),
                                item.getLabel(),
                                item.getGrams(),
                                item.getKcal(),
                                item.getKcalMin(),
                                item.getKcalMax(),
                                item.getProteinG(),
                                item.getCarbsG(),
                                item.getFatG(),
                                item.getConfidence(),
                                item.isUserCorrected()))
                        .toList());
    }

    public record ItemView(
            UUID id,
            UUID foodId,
            String label,
            double grams,
            double kcal,
            Double kcalMin,
            Double kcalMax,
            double proteinG,
            double carbsG,
            double fatG,
            Double confidence,
            boolean userCorrected) {
    }
}
