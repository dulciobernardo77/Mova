package com.mova.nutrition.domain;

import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface FoodItemRepository extends JpaRepository<FoodItem, UUID> {

    /**
     * Accent-insensitive substring search over the normalised name. Results prefer verified
     * records, then alphabetical order so the list is stable for pagination.
     *
     * <p>When {@code query} is null the catalogue head is returned, which the app uses to show
     * "alimentos mais registados" before the user types anything.
     */
    @Query("""
            select f from FoodItem f
            where (:query is null or f.nameNormalized like concat('%', :query, '%'))
            order by f.verified desc, f.name asc
            """)
    List<FoodItem> search(@Param("query") String query, Pageable pageable);
}
