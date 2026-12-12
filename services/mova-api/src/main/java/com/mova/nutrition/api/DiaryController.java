package com.mova.nutrition.api;

import com.mova.nutrition.api.dto.DayView;
import com.mova.nutrition.api.dto.LogMealRequest;
import com.mova.nutrition.api.dto.MealLogView;
import com.mova.nutrition.api.dto.TargetView;
import com.mova.nutrition.api.dto.UpdateTargetRequest;
import com.mova.nutrition.api.dto.WaterRequest;
import com.mova.nutrition.api.dto.WaterView;
import com.mova.nutrition.app.DiaryService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/nutrition")
@Tag(name = "Nutrition diary", description = "Meals, water and daily goals of the signed-in user")
public class DiaryController {

    private final DiaryService diaryService;

    public DiaryController(DiaryService diaryService) {
        this.diaryService = diaryService;
    }

    @GetMapping("/day")
    @Operation(summary = "Everything for one day: totals, meals, water and goal (defaults to today)")
    public DayView day(
            @RequestParam(name = "date", required = false)
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        return diaryService.day(date);
    }

    @PostMapping("/meals")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Log a meal (idempotent on clientId: replaying returns the same log)")
    public MealLogView logMeal(@Valid @RequestBody LogMealRequest request) {
        return diaryService.logMeal(request);
    }

    @DeleteMapping("/meals/{mealId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Remove a meal from the diary")
    public void deleteMeal(@PathVariable UUID mealId) {
        diaryService.deleteMeal(mealId);
    }

    @PostMapping("/water")
    @Operation(summary = "Add water for a day (idempotent on clientId) and return the new total")
    public WaterView logWater(@Valid @RequestBody WaterRequest request) {
        return diaryService.logWater(request);
    }

    @GetMapping("/targets")
    @Operation(summary = "Daily goal in force (DEFAULT until the user sets one)")
    public TargetView target() {
        return diaryService.target();
    }

    @PutMapping("/targets")
    @Operation(summary = "Set today's goal; earlier days keep the goal they had")
    public TargetView updateTarget(@Valid @RequestBody UpdateTargetRequest request) {
        return diaryService.updateTarget(request);
    }
}
