package com.mova.training.api.dto;

/**
 * The plan the user follows plus the day the rotation is on.
 *
 * <p>{@code nextDayIndex} is derived from the sessions logged since adoption, not from the weekday:
 * someone who trains three times in one weekend must still advance through the plan, and someone
 * who skips a week must not jump a day.
 */
public record ActivePlanView(PlanView plan, int nextDayIndex) {
}
