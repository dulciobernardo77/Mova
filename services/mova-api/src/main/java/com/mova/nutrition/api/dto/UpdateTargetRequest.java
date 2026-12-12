package com.mova.nutrition.api.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

/**
 * Manual override of the daily goal. Bounds keep obvious data-entry mistakes out without pretending
 * to know what is clinically right for a given person.
 */
public record UpdateTargetRequest(
        @Min(value = 800, message = "must be at least 800 kcal")
        @Max(value = 6000, message = "must be at most 6000 kcal")
        int kcal,
        @Min(value = 0, message = "must not be negative")
        @Max(value = 600, message = "must be at most 600 g")
        int proteinG,
        @Min(value = 0, message = "must not be negative")
        @Max(value = 900, message = "must be at most 900 g")
        int carbsG,
        @Min(value = 0, message = "must not be negative")
        @Max(value = 300, message = "must be at most 300 g")
        int fatG) {
}
