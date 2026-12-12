package com.mova.nutrition.api.dto;

import com.mova.nutrition.domain.NutritionTarget;
import java.time.LocalDate;

/** Daily goal in force. {@code strategy} tells the client where it came from (DEFAULT/MANUAL/PLAN). */
public record TargetView(
        String strategy,
        int kcal,
        int proteinG,
        int carbsG,
        int fatG,
        LocalDate effectiveFrom) {

    public static TargetView from(NutritionTarget target) {
        return new TargetView(
                target.getStrategy(),
                target.getKcal(),
                target.getProteinG(),
                target.getCarbsG(),
                target.getFatG(),
                target.getEffectiveFrom());
    }

    public static TargetView defaultTarget(LocalDate day) {
        return new TargetView("DEFAULT", 2000, 120, 250, 65, day);
    }
}
