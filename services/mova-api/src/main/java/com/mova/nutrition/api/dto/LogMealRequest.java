package com.mova.nutrition.api.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * A meal coming from the app.
 *
 * <p>An item either points at a catalogue food (the server computes the macros from grams, so the
 * client cannot invent calories) or carries its own numbers, which is how a confirmed AI proposal
 * or a manual "prato de calulu" gets logged.
 */
public record LogMealRequest(
        @NotNull(message = "clientId is required") UUID clientId,
        @NotNull(message = "mealType is required") String mealType,
        Instant loggedAt,
        String source,
        @Valid
        @NotEmpty(message = "at least one item is required")
        @Size(max = 20, message = "at most 20 items per meal")
        List<Item> items) {

    /**
     * Bounds mirror what food can physically be: grams of any macro cannot exceed grams of food, and
     * a negative number is never a measurement. {@code confidence} is always a 0..1 probability.
     */
    public record Item(
            UUID foodId,
            @Size(max = 160, message = "label must have at most 160 characters") String label,
            @NotNull(message = "grams is required")
            @DecimalMin(value = "1.0", message = "must be at least 1 gram")
            @DecimalMax(value = "5000.0", message = "must be at most 5000 grams")
            Double grams,
            @DecimalMin(value = "0.0", message = "must not be negative")
            @DecimalMax(value = "10000.0", message = "must be at most 10000 kcal")
            Double kcal,
            @DecimalMin(value = "0.0", message = "must not be negative")
            @DecimalMax(value = "5000.0", message = "must be at most 5000 grams")
            Double proteinG,
            @DecimalMin(value = "0.0", message = "must not be negative")
            @DecimalMax(value = "5000.0", message = "must be at most 5000 grams")
            Double carbsG,
            @DecimalMin(value = "0.0", message = "must not be negative")
            @DecimalMax(value = "5000.0", message = "must be at most 5000 grams")
            Double fatG,
            @DecimalMin(value = "0.0", message = "must not be negative")
            @DecimalMax(value = "10000.0", message = "must be at most 10000 kcal")
            Double kcalMin,
            @DecimalMin(value = "0.0", message = "must not be negative")
            @DecimalMax(value = "10000.0", message = "must be at most 10000 kcal")
            Double kcalMax,
            @DecimalMin(value = "0.0", message = "must be between 0 and 1")
            @DecimalMax(value = "1.0", message = "must be between 0 and 1")
            Double confidence) {
    }
}
