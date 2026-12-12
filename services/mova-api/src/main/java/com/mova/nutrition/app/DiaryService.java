package com.mova.nutrition.app;

import com.mova.core.error.ApiException;
import com.mova.core.security.CurrentUser;
import com.mova.core.util.Uuids;
import com.mova.nutrition.api.dto.DayView;
import com.mova.nutrition.api.dto.LogMealRequest;
import com.mova.nutrition.api.dto.MacroTotals;
import com.mova.nutrition.api.dto.MealLogView;
import com.mova.nutrition.api.dto.TargetView;
import com.mova.nutrition.api.dto.UpdateTargetRequest;
import com.mova.nutrition.api.dto.WaterRequest;
import com.mova.nutrition.api.dto.WaterView;
import com.mova.nutrition.domain.FoodItem;
import com.mova.nutrition.domain.FoodItemRepository;
import com.mova.nutrition.domain.MealLog;
import com.mova.nutrition.domain.MealLogItem;
import com.mova.nutrition.domain.MealLogRepository;
import com.mova.nutrition.domain.MealType;
import com.mova.nutrition.domain.NutritionTarget;
import com.mova.nutrition.domain.NutritionTargetRepository;
import com.mova.nutrition.domain.WaterLog;
import com.mova.nutrition.domain.WaterLogRepository;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.Supplier;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Food diary: meals, water and daily goals.
 *
 * <p>Three rules shape this service:
 * <ul>
 *   <li>Writes are idempotent on {@code clientId}, because the app queues them offline and replays
 *       after a flaky connection. The database enforces it, so two retries racing on the same id
 *       cannot both insert.</li>
 *   <li>The day an entry belongs to is derived from its stored timestamp, never from the clock at
 *       read time: a write queued before midnight and replayed after it still belongs to
 *       yesterday.</li>
 *   <li>The server, not the client, turns grams into macros when a catalogue food is referenced.
 *       Free-text items carry their own numbers and must say where they came from.</li>
 * </ul>
 */
@Service
public class DiaryService {

    /** Angola has no DST, so a local day is a stable window; keep it in one place. */
    static final ZoneId ZONE = ZoneId.of("Africa/Luanda");

    /** After losing the insert race, how long to wait for the winner's row to become visible. */
    private static final int RACE_ATTEMPTS = 20;
    private static final long RACE_BACKOFF_MS = 50;

    private final MealLogRepository meals;
    private final WaterLogRepository waterLogs;
    private final NutritionTargetRepository targets;
    private final FoodItemRepository foods;

    /**
     * Inserts run in their own transaction. When two writes race on the same {@code clientId} the
     * loser's insert fails, and that failure must not mark the surrounding transaction for
     * rollback: it still has to read back the winner's row.
     */
    private final TransactionTemplate insert;

    public DiaryService(MealLogRepository meals,
                        WaterLogRepository waterLogs,
                        NutritionTargetRepository targets,
                        FoodItemRepository foods,
                        PlatformTransactionManager transactionManager) {
        this.meals = meals;
        this.waterLogs = waterLogs;
        this.targets = targets;
        this.foods = foods;
        this.insert = new TransactionTemplate(transactionManager);
        this.insert.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    @Transactional
    public MealLogView logMeal(LogMealRequest request) {
        UUID userId = CurrentUser.id();

        // Replay of a queued write: return the original instead of double counting.
        return meals.findByUserIdAndClientId(userId, request.clientId())
                .map(MealLogView::from)
                .orElseGet(() -> create(userId, request));
    }

    @Transactional
    public void deleteMeal(UUID mealId) {
        MealLog log = meals.findByIdAndUserId(mealId, CurrentUser.id())
                .orElseThrow(() -> ApiException.notFound("meal_log_not_found", "Meal log not found"));
        meals.delete(log);
    }

    @Transactional(readOnly = true)
    public DayView day(LocalDate date) {
        UUID userId = CurrentUser.id();
        LocalDate day = date == null ? LocalDate.now(ZONE) : date;
        Instant from = day.atStartOfDay(ZONE).toInstant();
        Instant to = day.plusDays(1).atStartOfDay(ZONE).toInstant();

        List<MealLog> logs = meals.findDay(userId, from, to);
        return new DayView(
                day,
                totals(logs),
                targetOn(userId, day),
                (int) waterLogs.sumMl(userId, from, to),
                logs.stream().map(MealLogView::from).toList());
    }

    @Transactional
    public WaterView logWater(WaterRequest request) {
        UUID userId = CurrentUser.id();

        // Replay or new write: either way the stored row decides which day this water belongs to.
        WaterLog log = waterLogs.findByUserIdAndClientId(userId, request.clientId())
                .orElseGet(() -> insertWater(userId, request));

        LocalDate day = log.getLoggedAt().atZone(ZONE).toLocalDate();
        Instant from = day.atStartOfDay(ZONE).toInstant();
        Instant to = day.plusDays(1).atStartOfDay(ZONE).toInstant();
        return new WaterView(day, (int) waterLogs.sumMl(userId, from, to));
    }

    @Transactional(readOnly = true)
    public TargetView target() {
        UUID userId = CurrentUser.id();
        LocalDate today = LocalDate.now(ZONE);
        return targetOn(userId, today);
    }

    /** Goals are versioned by day: revising today does not rewrite yesterday's compliance. */
    @Transactional
    public TargetView updateTarget(UpdateTargetRequest request) {
        UUID userId = CurrentUser.id();
        LocalDate today = LocalDate.now(ZONE);

        NutritionTarget target = targets.findByUserIdAndEffectiveFrom(userId, today)
                .map(existing -> {
                    existing.revise(request.kcal(), request.proteinG(), request.carbsG(), request.fatG(), "MANUAL");
                    return existing;
                })
                .orElseGet(() -> new NutritionTarget(Uuids.v7(), userId, "MANUAL", request.kcal(),
                        request.proteinG(), request.carbsG(), request.fatG(), today));

        return TargetView.from(targets.save(target));
    }

    private MealLogView create(UUID userId, LogMealRequest request) {
        Instant loggedAt = request.loggedAt() == null ? Instant.now() : request.loggedAt();
        MealLog log = new MealLog(Uuids.v7(), userId, loggedAt,
                MealType.from(request.mealType()), request.source(), request.clientId());

        for (LogMealRequest.Item item : request.items()) {
            log.addItem(toItem(item));
        }

        try {
            MealLog saved = insert.execute(status -> meals.save(log));
            return MealLogView.from(saved);
        } catch (DataIntegrityViolationException race) {
            return MealLogView.from(
                    awaitStored(race, () -> meals.findByUserIdAndClientId(userId, request.clientId())));
        }
    }

    private WaterLog insertWater(UUID userId, WaterRequest request) {
        Instant loggedAt = request.loggedAt() == null ? Instant.now() : request.loggedAt();
        WaterLog log = new WaterLog(Uuids.v7(), userId, request.amountMl(), loggedAt, request.clientId());

        try {
            WaterLog saved = insert.execute(status -> waterLogs.save(log));
            return saved;
        } catch (DataIntegrityViolationException race) {
            return awaitStored(race, () -> waterLogs.findByUserIdAndClientId(userId, request.clientId()));
        }
    }

    /**
     * The loser of a clientId race answers with the row the winner wrote, so a retried queued write
     * looks the same as the original instead of failing with a 500. The winner may commit a beat
     * after our insert aborts, hence the short bounded wait.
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

    private MealLogItem toItem(LogMealRequest.Item item) {
        double grams = item.grams();
        double factor = grams / 100.0;

        if (item.foodId() != null) {
            FoodItem food = foods.findById(item.foodId())
                    .orElseThrow(() -> ApiException.notFound("food_not_found",
                            "Food not found: " + item.foodId()));
            MealLogItem logged = new MealLogItem(Uuids.v7(), food.getId(), food.getName(), grams,
                    round(food.getKcalPer100g() * factor),
                    round(food.getProteinPer100g() * factor),
                    round(food.getCarbsPer100g() * factor),
                    round(food.getFatPer100g() * factor),
                    item.confidence());
            return logged;
        }

        if (item.label() == null || item.label().isBlank()) {
            throw ApiException.badRequest("item_needs_food_or_label",
                    "Each item needs a foodId from the catalogue or a label");
        }
        if (item.kcal() == null) {
            throw ApiException.badRequest("item_needs_kcal",
                    "Free-text items must carry kcal (the catalogue is the only source of truth)");
        }
        validateNumbers(item);

        MealLogItem logged = new MealLogItem(
                Uuids.v7(),
                null,
                item.label().trim(),
                grams,
                round(item.kcal()),
                round(nullToZero(item.proteinG())),
                round(nullToZero(item.carbsG())),
                round(nullToZero(item.fatG())),
                item.confidence());
        logged.withKcalRange(item.kcalMin(), item.kcalMax());
        return logged;
    }

    /**
     * Free-text numbers come from the client, so their coherence is checked here: bean validation
     * only sees one field at a time, and an estimate outside its own uncertainty range is a bug in
     * whatever produced it.
     */
    private static void validateNumbers(LogMealRequest.Item item) {
        double kcal = item.kcal();
        Double min = item.kcalMin();
        Double max = item.kcalMax();

        if (min != null && max != null && min > max) {
            throw ApiException.badRequest("invalid_kcal_range",
                    "kcalMin must not be greater than kcalMax");
        }
        if ((min != null && kcal < min) || (max != null && kcal > max)) {
            throw ApiException.badRequest("invalid_kcal_range",
                    "kcal must be within the informed kcalMin..kcalMax range");
        }
    }

    private TargetView targetOn(UUID userId, LocalDate day) {
        return targets.findFirstByUserIdAndEffectiveFromLessThanEqualOrderByEffectiveFromDesc(userId, day)
                .map(TargetView::from)
                .orElseGet(() -> TargetView.defaultTarget(day));
    }

    private static MacroTotals totals(List<MealLog> logs) {
        double kcal = 0;
        double protein = 0;
        double carbs = 0;
        double fat = 0;

        for (MealLog log : logs) {
            for (MealLogItem item : log.getItems()) {
                kcal += item.getKcal();
                protein += item.getProteinG();
                carbs += item.getCarbsG();
                fat += item.getFatG();
            }
        }

        return new MacroTotals(round(kcal), round(protein), round(carbs), round(fat));
    }

    private static double nullToZero(Double value) {
        return value == null ? 0 : value;
    }

    private static double round(double value) {
        return Math.round(value * 10d) / 10d;
    }
}
