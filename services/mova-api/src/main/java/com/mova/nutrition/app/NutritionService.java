package com.mova.nutrition.app;

import com.mova.core.error.ApiException;
import com.mova.core.util.Text;
import com.mova.nutrition.api.dto.FoodView;
import com.mova.nutrition.domain.FoodItem;
import com.mova.nutrition.domain.FoodItemRepository;
import com.mova.nutrition.domain.FoodServing;
import com.mova.nutrition.domain.FoodServingRepository;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class NutritionService {

    private static final int DEFAULT_LIMIT = 20;
    private static final int MAX_LIMIT = 50;

    private final FoodItemRepository foods;
    private final FoodServingRepository servings;

    public NutritionService(FoodItemRepository foods, FoodServingRepository servings) {
        this.foods = foods;
        this.servings = servings;
    }

    @Transactional(readOnly = true)
    public List<FoodView> search(String query, Integer limit) {
        String normalized = Text.normalize(Text.trimToNull(query));
        int pageSize = limit == null ? DEFAULT_LIMIT : Math.clamp(limit, 1, MAX_LIMIT);

        List<FoodItem> items = foods.search(normalized == null ? "" : normalized, PageRequest.of(0, pageSize));
        if (items.isEmpty()) {
            return List.of();
        }

        Map<UUID, List<FoodServing>> servingsByFood = servings
                .findByFoodIdIn(items.stream().map(FoodItem::getId).toList())
                .stream()
                .collect(Collectors.groupingBy(FoodServing::getFoodId));

        return items.stream()
                .map(item -> toView(item, servingsByFood.getOrDefault(item.getId(), List.of()), false))
                .toList();
    }

    @Transactional(readOnly = true)
    public FoodView get(UUID foodId) {
        FoodItem item = foods.findById(foodId)
                .orElseThrow(() -> ApiException.notFound("food_not_found", "Food not found"));
        List<FoodServing> portions = servings.findByFoodIdIn(List.of(foodId));
        return toView(item, portions, true);
    }

    private FoodView toView(FoodItem item, List<FoodServing> portions, boolean includeAllServings) {
        FoodServing defaultServing = portions.stream()
                .filter(FoodServing::isDefaultServing)
                .findFirst()
                .orElse(portions.isEmpty() ? null : portions.getFirst());

        return new FoodView(
                item.getId(),
                item.getName(),
                item.getCategory(),
                item.getRegion(),
                item.isVerified(),
                item.getConfidence(),
                new FoodView.Macros(
                        item.getKcalPer100g(),
                        item.getProteinPer100g(),
                        item.getCarbsPer100g(),
                        item.getFatPer100g(),
                        item.getFiberPer100g()),
                defaultServing == null
                        ? null
                        : new FoodView.ServingView(defaultServing.getLabel(), defaultServing.getGrams()),
                includeAllServings
                        ? portions.stream()
                                .map(portion -> new FoodView.ServingView(portion.getLabel(), portion.getGrams()))
                                .toList()
                        : null);
    }
}
