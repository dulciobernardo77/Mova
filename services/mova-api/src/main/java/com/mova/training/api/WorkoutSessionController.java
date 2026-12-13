package com.mova.training.api;

import com.mova.training.api.dto.LogSessionRequest;
import com.mova.training.api.dto.SessionDayView;
import com.mova.training.api.dto.WorkoutSessionView;
import com.mova.training.app.WorkoutLogService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.LocalDate;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/training/sessions")
@Tag(name = "Training", description = "Exercise library and workout building blocks")
public class WorkoutSessionController {

    private final WorkoutLogService workoutLogService;

    public WorkoutSessionController(WorkoutLogService workoutLogService) {
        this.workoutLogService = workoutLogService;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Log a performed workout (idempotent on clientId: replaying returns the same session)")
    public WorkoutSessionView log(@Valid @RequestBody LogSessionRequest request) {
        return workoutLogService.logSession(request);
    }

    @GetMapping
    @Operation(summary = "Workouts of one day with totals (defaults to today)")
    public SessionDayView day(
            @RequestParam(name = "date", required = false)
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return workoutLogService.day(date);
    }
}
