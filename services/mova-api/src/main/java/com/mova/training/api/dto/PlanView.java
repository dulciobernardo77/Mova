package com.mova.training.api.dto;

import com.mova.training.domain.Exercise;
import com.mova.training.domain.PlanExercise;
import com.mova.training.domain.WorkoutPlan;
import com.mova.training.domain.WorkoutPlanDay;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** A plan with everything the training screen needs to render the rotation. */
public record PlanView(
        UUID id,
        String title,
        String goal,
        String level,
        String location,
        int daysPerWeek,
        boolean template,
        List<DayView> days) {

    public static PlanView from(WorkoutPlan plan, Map<UUID, Exercise> catalogue) {
        List<DayView> days = plan.getDaysInOrder().stream()
                .map(day -> DayView.from(day, catalogue))
                .toList();

        return new PlanView(
                plan.getId(),
                plan.getTitle(),
                plan.getGoal(),
                plan.getLevel(),
                plan.getLocation(),
                plan.getDaysPerWeek(),
                plan.isTemplate(),
                days);
    }

    public record DayView(UUID id, int dayIndex, String title, String focus, List<ExerciseView> exercises) {

        static DayView from(WorkoutPlanDay day, Map<UUID, Exercise> catalogue) {
            List<ExerciseView> exercises = day.getExercisesInOrder().stream()
                    .map(item -> ExerciseView.from(item, catalogue.get(item.getExerciseId())))
                    .toList();
            return new DayView(day.getId(), day.getDayIndex(), day.getTitle(), day.getFocus(), exercises);
        }
    }

    /** A prescribed exercise; the name is resolved from the library so the client never joins. */
    public record ExerciseView(
            UUID exerciseId,
            String name,
            String muscleGroup,
            String equipment,
            int sets,
            int repsMin,
            int repsMax,
            int restSeconds,
            String notes) {

        static ExerciseView from(PlanExercise item, Exercise exercise) {
            return new ExerciseView(
                    item.getExerciseId(),
                    exercise == null ? null : exercise.getName(),
                    exercise == null ? null : exercise.getMuscleGroup(),
                    exercise == null ? null : exercise.getEquipment(),
                    item.getSets(),
                    item.getRepsMin(),
                    item.getRepsMax(),
                    item.getRestSeconds(),
                    item.getNotes());
        }
    }
}
