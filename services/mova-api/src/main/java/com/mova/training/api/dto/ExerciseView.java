package com.mova.training.api.dto;

import com.mova.training.domain.Exercise;
import java.util.UUID;

public record ExerciseView(
        UUID id,
        String name,
        String slug,
        String muscleGroup,
        String equipment,
        String difficulty,
        boolean unilateral,
        String instructions,
        String demoVideoUrl) {

    public static ExerciseView from(Exercise exercise) {
        return new ExerciseView(
                exercise.getId(),
                exercise.getName(),
                exercise.getSlug(),
                exercise.getMuscleGroup(),
                exercise.getEquipment(),
                exercise.getDifficulty(),
                exercise.isUnilateral(),
                exercise.getInstructions(),
                exercise.getDemoVideoUrl());
    }
}
