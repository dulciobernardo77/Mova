package com.mova.training.app;

import com.mova.core.error.ApiException;
import com.mova.core.security.CurrentUser;
import com.mova.core.util.Text;
import com.mova.core.util.Uuids;
import com.mova.training.api.dto.LogSessionRequest;
import com.mova.training.api.dto.SessionDayView;
import com.mova.training.api.dto.WorkoutSessionView;
import com.mova.training.domain.Exercise;
import com.mova.training.domain.ExerciseRepository;
import com.mova.training.domain.WorkoutPlanDayRepository;
import com.mova.training.domain.WorkoutSession;
import com.mova.training.domain.WorkoutSessionRepository;
import com.mova.training.domain.WorkoutSet;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.function.Supplier;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Performed workouts: the write the training screen queues when the phone has no signal.
 *
 * <p>Same two rules as the diary: a write is idempotent on {@code clientId}, so replaying a queued
 * session never duplicates it, and the day a session belongs to comes from its stored
 * {@code startedAt}, never from the clock at read time.
 */
@Service
public class WorkoutLogService {

    /** Angola has no DST, so a local day is a stable window; keep it in one place. */
    static final ZoneId ZONE = ZoneId.of("Africa/Luanda");

    private static final int RACE_ATTEMPTS = 20;
    private static final long RACE_BACKOFF_MS = 50;

    private final WorkoutSessionRepository sessions;
    private final ExerciseRepository exercises;
    private final WorkoutPlanDayRepository planDays;

    /**
     * Inserts run in their own transaction so losing the clientId race does not mark the
     * surrounding transaction for rollback: it still has to read back the winner's row.
     */
    private final TransactionTemplate insert;

    public WorkoutLogService(WorkoutSessionRepository sessions,
                             ExerciseRepository exercises,
                             WorkoutPlanDayRepository planDays,
                             PlatformTransactionManager transactionManager) {
        this.sessions = sessions;
        this.exercises = exercises;
        this.planDays = planDays;
        this.insert = new TransactionTemplate(transactionManager);
        this.insert.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    @Transactional
    public WorkoutSessionView logSession(LogSessionRequest request) {
        UUID userId = CurrentUser.id();

        // Replay of a queued write: return the original instead of training twice.
        return sessions.findByUserIdAndClientId(userId, request.clientId())
                .map(WorkoutSessionView::from)
                .orElseGet(() -> create(userId, request));
    }

    @Transactional(readOnly = true)
    public SessionDayView day(LocalDate date) {
        UUID userId = CurrentUser.id();
        LocalDate day = date == null ? LocalDate.now(ZONE) : date;
        Instant from = day.atStartOfDay(ZONE).toInstant();
        Instant to = day.plusDays(1).atStartOfDay(ZONE).toInstant();

        List<WorkoutSessionView> items = sessions.findDay(userId, from, to).stream()
                .map(WorkoutSessionView::from)
                .toList();

        int setCount = items.stream().mapToInt(WorkoutSessionView::setCount).sum();
        double volume = items.stream().mapToDouble(WorkoutSessionView::volumeKg).sum();
        return new SessionDayView(day, items.size(), setCount, Math.round(volume * 10d) / 10d, items);
    }

    private WorkoutSessionView create(UUID userId, LogSessionRequest request) {
        requireCatalogueExercises(request.sets());

        Instant startedAt = request.startedAt() == null ? Instant.now() : request.startedAt();
        WorkoutSession session = new WorkoutSession(
                Uuids.v7(),
                userId,
                startedAt,
                request.finishedAt(),
                request.perceivedEffort(),
                Text.trimToNull(request.notes()),
                request.clientId());

        // A stale plan reference must never lose the workout: the queue may deliver a session whose
        // plan was replaced while the phone was offline, so an unknown day is simply dropped.
        UUID planDayId = request.planDayId();
        if (planDayId != null && planDays.existsByIdAndPlanOwnerId(planDayId, userId)) {
            session.followsPlanDay(planDayId);
        }

        int index = 1;
        for (LogSessionRequest.SetItem item : request.sets()) {
            session.addSet(new WorkoutSet(
                    Uuids.v7(),
                    item.exerciseId(),
                    index++,
                    item.reps(),
                    item.weightKg() == null ? 0 : item.weightKg(),
                    item.rpe()));
        }

        try {
            WorkoutSession saved = insert.execute(status -> sessions.save(session));
            return WorkoutSessionView.from(saved);
        } catch (DataIntegrityViolationException race) {
            return WorkoutSessionView.from(
                    awaitStored(race, () -> sessions.findByUserIdAndClientId(userId, request.clientId())));
        }
    }

    /**
     * A set can only reference the curated library: accepting an arbitrary id would make the
     * history unreadable the moment the id is not there to resolve the name.
     */
    private void requireCatalogueExercises(List<LogSessionRequest.SetItem> items) {
        Set<UUID> ids = new HashSet<>();
        items.forEach(item -> ids.add(item.exerciseId()));

        List<Exercise> found = exercises.findAllById(ids);
        if (found.size() != ids.size()) {
            Set<UUID> known = new HashSet<>();
            found.forEach(exercise -> known.add(exercise.getId()));
            UUID missing = ids.stream().filter(id -> !known.contains(id)).findFirst().orElseThrow();
            throw ApiException.notFound("exercise_not_found", "Exercise not found: " + missing);
        }
    }

    /**
     * The loser of a clientId race answers with the row the winner wrote, so a retried queued write
     * looks the same as the original instead of failing with a 500.
     */
    private static <T> T awaitStored(RuntimeException race, Supplier<Optional<T>> lookup) {
        for (int attempt = 0; attempt < RACE_ATTEMPTS; attempt++) {
            pause();
            Optional<T> stored = lookup.get();
            if (stored.isPresent()) {
                return stored.get();
            }
        }
        throw race;
    }

    private static void pause() {
        try {
            Thread.sleep(RACE_BACKOFF_MS);
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
        }
    }
}
