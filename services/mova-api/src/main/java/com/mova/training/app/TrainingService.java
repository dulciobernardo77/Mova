package com.mova.training.app;

import com.mova.core.error.ApiException;
import com.mova.core.util.Text;
import com.mova.training.api.dto.ExerciseView;
import com.mova.training.domain.Exercise;
import com.mova.training.domain.ExerciseRepository;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class TrainingService {

    private static final int DEFAULT_LIMIT = 30;
    private static final int MAX_LIMIT = 100;

    private final ExerciseRepository exercises;

    public TrainingService(ExerciseRepository exercises) {
        this.exercises = exercises;
    }

    @Transactional(readOnly = true)
    public List<ExerciseView> searchExercises(String query, String muscleGroup, String equipment,
                                              Integer limit) {
        String normalizedQuery = Text.normalize(Text.trimToNull(query));
        int pageSize = limit == null ? DEFAULT_LIMIT : Math.min(Math.max(limit, 1), MAX_LIMIT);

        return exercises.search(
                        normalizedQuery == null ? "" : normalizedQuery,
                        uppercaseOrEmpty(muscleGroup),
                        uppercaseOrEmpty(equipment),
                        PageRequest.of(0, pageSize))
                .stream()
                .map(ExerciseView::from)
                .toList();
    }

    @Transactional(readOnly = true)
    public ExerciseView getExercise(UUID exerciseId) {
        Exercise exercise = exercises.findById(exerciseId)
                .orElseThrow(() -> ApiException.notFound("exercise_not_found", "Exercise not found"));
        return ExerciseView.from(exercise);
    }

    private String uppercaseOrEmpty(String value) {
        String trimmed = Text.trimToNull(value);
        return trimmed == null ? "" : trimmed.toUpperCase(Locale.ROOT);
    }
}
