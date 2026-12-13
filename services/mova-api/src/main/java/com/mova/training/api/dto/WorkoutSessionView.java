package com.mova.training.api.dto;

import com.mova.training.domain.WorkoutSession;
import com.mova.training.domain.WorkoutSet;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;

public record WorkoutSessionView(
        UUID id,
        UUID clientId,
        UUID planDayId,
        Instant startedAt,
        Instant finishedAt,
        Integer perceivedEffort,
        String notes,
        int setCount,
        int totalReps,
        double volumeKg,
        List<SetView> sets) {

    public static WorkoutSessionView from(WorkoutSession session) {
        List<WorkoutSet> ordered = session.getSets().stream()
                .sorted(Comparator.comparingInt(WorkoutSet::getSetIndex))
                .toList();

        int totalReps = ordered.stream().mapToInt(WorkoutSet::getReps).sum();
        double volume = ordered.stream()
                .mapToDouble(set -> set.getReps() * set.getWeightKg())
                .sum();

        return new WorkoutSessionView(
                session.getId(),
                session.getClientId(),
                session.getPlanDayId(),
                session.getStartedAt(),
                session.getFinishedAt(),
                session.getPerceivedEffort(),
                session.getNotes(),
                ordered.size(),
                totalReps,
                round(volume),
                ordered.stream().map(SetView::from).toList());
    }

    private static double round(double value) {
        return Math.round(value * 10d) / 10d;
    }

    public record SetView(UUID exerciseId, int setIndex, int reps, double weightKg, Double rpe) {

        static SetView from(WorkoutSet set) {
            return new SetView(set.getExerciseId(), set.getSetIndex(), set.getReps(),
                    set.getWeightKg(), set.getRpe());
        }
    }
}
