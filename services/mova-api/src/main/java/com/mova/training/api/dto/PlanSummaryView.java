package com.mova.training.api.dto;

import com.mova.training.domain.WorkoutPlan;
import java.util.List;
import java.util.UUID;

/** One card in the plan picker: enough to choose, without the exercise list. */
public record PlanSummaryView(
        UUID id,
        String title,
        String goal,
        String level,
        String location,
        int daysPerWeek,
        List<String> days) {

    public static PlanSummaryView from(WorkoutPlan plan) {
        return new PlanSummaryView(
                plan.getId(),
                plan.getTitle(),
                plan.getGoal(),
                plan.getLevel(),
                plan.getLocation(),
                plan.getDaysPerWeek(),
                plan.getDaysInOrder().stream().map(day -> day.getTitle()).toList());
    }
}
