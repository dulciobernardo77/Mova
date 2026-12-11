package com.mova.training.domain;

import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ExerciseRepository extends JpaRepository<Exercise, UUID> {

    @Query("""
            select e from Exercise e
            where (:query is null or lower(e.name) like concat('%', :query, '%'))
              and (:muscleGroup is null or e.muscleGroup = :muscleGroup)
              and (:equipment is null or e.equipment = :equipment)
            order by e.difficulty asc, e.name asc
            """)
    List<Exercise> search(@Param("query") String query,
                          @Param("muscleGroup") String muscleGroup,
                          @Param("equipment") String equipment,
                          Pageable pageable);
}
