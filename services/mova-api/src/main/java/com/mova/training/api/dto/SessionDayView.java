package com.mova.training.api.dto;

import java.time.LocalDate;
import java.util.List;

/**
 * One day of training. {@code sessions}, {@code sets} and {@code volumeKg} are totals so the
 * training screen can summarise the day without walking the list.
 */
public record SessionDayView(
        LocalDate date,
        int sessions,
        int sets,
        double volumeKg,
        List<WorkoutSessionView> items) {
}
