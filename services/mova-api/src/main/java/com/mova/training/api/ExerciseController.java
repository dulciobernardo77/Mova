package com.mova.training.api;

import com.mova.training.api.dto.ExerciseView;
import com.mova.training.app.TrainingService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.List;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/exercises")
@Tag(name = "Training", description = "Exercise library and workout building blocks")
public class ExerciseController {

    private final TrainingService trainingService;

    public ExerciseController(TrainingService trainingService) {
        this.trainingService = trainingService;
    }

    @GetMapping
    @Operation(summary = "Search the exercise library")
    public List<ExerciseView> search(
            @RequestParam(name = "q", required = false) String query,
            @RequestParam(name = "muscleGroup", required = false) String muscleGroup,
            @RequestParam(name = "equipment", required = false) String equipment,
            @RequestParam(name = "limit", required = false) Integer limit) {
        return trainingService.searchExercises(query, muscleGroup, equipment, limit);
    }

    @GetMapping("/{exerciseId}")
    @Operation(summary = "Get one exercise with its instructions")
    public ExerciseView get(@PathVariable UUID exerciseId) {
        return trainingService.getExercise(exerciseId);
    }
}
