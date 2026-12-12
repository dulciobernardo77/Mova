package com.mova.training.domain;

import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ExerciseRepository extends JpaRepository<Exercise, UUID> {

    /**
     * Blank ("") string means "no filter". Sentinels are used instead of null parameters because
     * PostgreSQL cannot infer the type of an unbound parameter inside a string concatenation.
     */
    @Query("""
            select e from Exercise e
            where (:query = '' or e.nameNormalized like concat('%', :query, '%'))
              and (:muscleGroup = '' or e.muscleGroup = :muscleGroup)
              and (:equipment = '' or e.equipment = :equipment)
            order by e.difficulty asc, e.name asc
            """)
    List<Exercise> search(@Param("query") String query,
                          @Param("muscleGroup") String muscleGroup,
                          @Param("equipment") String equipment,
                          Pageable pageable);
}
