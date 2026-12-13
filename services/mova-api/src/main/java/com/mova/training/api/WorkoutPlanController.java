package com.mova.training.api;

import com.mova.training.api.dto.ActivePlanView;
import com.mova.training.api.dto.PlanSummaryView;
import com.mova.training.api.dto.PlanView;
import com.mova.training.app.WorkoutPlanService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/training/plans")
@Tag(name = "Training", description = "Exercise library and workout building blocks")
public class WorkoutPlanController {

    private final WorkoutPlanService workoutPlanService;

    public WorkoutPlanController(WorkoutPlanService workoutPlanService) {
        this.workoutPlanService = workoutPlanService;
    }

    @GetMapping
    @Operation(summary = "MOVA plan templates that can be adopted")
    public List<PlanSummaryView> templates() {
        return workoutPlanService.templates();
    }

    @GetMapping("/active")
    @Operation(summary = "The plan being followed and the day the rotation is on (404 when none)")
    public ActivePlanView active() {
        return workoutPlanService.active();
    }

    @GetMapping("/{id}")
    @Operation(summary = "One plan with days and prescribed exercises")
    public PlanView detail(@PathVariable UUID id) {
        return workoutPlanService.detail(id);
    }

    @PostMapping("/{id}/adopt")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Copy a template into a private plan (idempotent on the template title)")
    public PlanView adopt(@PathVariable UUID id) {
        return workoutPlanService.adopt(id);
    }
}
