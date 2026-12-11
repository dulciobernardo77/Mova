package com.mova.nutrition.api;

import com.mova.nutrition.api.dto.FoodView;
import com.mova.nutrition.app.NutritionService;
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
@RequestMapping("/api/v1/foods")
@Tag(name = "Nutrition", description = "Reference food catalogue, including Angolan dishes")
public class FoodController {

    private final NutritionService nutritionService;

    public FoodController(NutritionService nutritionService) {
        this.nutritionService = nutritionService;
    }

    @GetMapping
    @Operation(summary = "Search foods by name (accent-insensitive)")
    public List<FoodView> search(@RequestParam(name = "q", required = false) String query,
                                 @RequestParam(name = "limit", required = false) Integer limit) {
        return nutritionService.search(query, limit);
    }

    @GetMapping("/{foodId}")
    @Operation(summary = "Get a food with all household portions")
    public FoodView get(@PathVariable UUID foodId) {
        return nutritionService.get(foodId);
    }
}
