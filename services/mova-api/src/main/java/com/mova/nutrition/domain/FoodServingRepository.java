package com.mova.nutrition.domain;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface FoodServingRepository extends JpaRepository<FoodServing, UUID> {

    List<FoodServing> findByFoodIdIn(Collection<UUID> foodIds);
}
