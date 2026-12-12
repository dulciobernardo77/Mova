package com.mova.nutrition.api.dto;

import java.time.LocalDate;
import java.util.List;

/** Everything the "Hoje" screen needs for one day, in a single round trip (data-light by design). */
public record DayView(
        LocalDate date,
        MacroTotals totals,
        TargetView target,
        int waterMl,
        List<MealLogView> meals) {
}
