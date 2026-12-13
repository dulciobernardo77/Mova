package com.mova.training.app;

import com.mova.core.error.ApiException;
import com.mova.core.security.CurrentUser;
import com.mova.core.util.Uuids;
import com.mova.training.api.dto.ActivePlanView;
import com.mova.training.api.dto.PlanSummaryView;
import com.mova.training.api.dto.PlanView;
import com.mova.training.domain.Exercise;
import com.mova.training.domain.ExerciseRepository;
import com.mova.training.domain.PlanExercise;
import com.mova.training.domain.WorkoutPlan;
import com.mova.training.domain.WorkoutPlanDay;
import com.mova.training.domain.WorkoutPlanRepository;
import com.mova.training.domain.WorkoutSessionRepository;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Plans the user can follow.
 *
 * <p>Two rules shape this service. Adoption copies a template into a private plan, so editorial
 * changes never rewrite what somebody is training. And the rotation is driven by how many sessions
 * the user logged since adoption — a weekend of three workouts advances three days, a skipped week
 * advances none, and the calendar never decides for the user.
 */
@Service
public class WorkoutPlanService {

    private final WorkoutPlanRepository plans;
    private final WorkoutSessionRepository sessions;
    private final ExerciseRepository exercises;

    public WorkoutPlanService(WorkoutPlanRepository plans,
                              WorkoutSessionRepository sessions,
                              ExerciseRepository exercises) {
        this.plans = plans;
        this.sessions = sessions;
        this.exercises = exercises;
    }

    @Transactional(readOnly = true)
    public List<PlanSummaryView> templates() {
        return plans.findTemplates().stream().map(PlanSummaryView::from).toList();
    }

    /** A template is public; a private plan is only visible to its owner. */
    @Transactional(readOnly = true)
    public PlanView detail(UUID id) {
        WorkoutPlan plan = plans.findDetailed(id)
                .orElseThrow(() -> ApiException.notFound("plan_not_found", "Plan not found: " + id));

        if (!plan.isTemplate() && !CurrentUser.id().equals(plan.getOwnerId())) {
            throw ApiException.notFound("plan_not_found", "Plan not found: " + id);
        }
        return PlanView.from(plan, catalogue(plan));
    }

    /**
     * Adopting the same template twice returns the copy that already exists: the button is a single
     * action in the UI, and a retried request after a timeout must not leave two plans behind.
     */
    @Transactional
    public PlanView adopt(UUID templateId) {
        UUID userId = CurrentUser.id();

        WorkoutPlan template = plans.findDetailed(templateId)
                .orElseThrow(() -> ApiException.notFound("plan_not_found", "Plan not found: " + templateId));
        if (!template.isTemplate()) {
            throw ApiException.badRequest("plan_not_template", "Only MOVA templates can be adopted");
        }

        WorkoutPlan existing = plans.findFirstByOwnerIdAndTitleAndTemplateFalse(userId, template.getTitle())
                .flatMap(plan -> plans.findDetailed(plan.getId()))
                .orElse(null);
        if (existing != null) {
            return PlanView.from(existing, catalogue(existing));
        }

        WorkoutPlan copy = copyOf(template, userId);
        WorkoutPlan saved = plans.save(copy);
        return PlanView.from(saved, catalogue(saved));
    }

    /** The plan in force plus the day the rotation is on; 404 when no plan was adopted yet. */
    @Transactional(readOnly = true)
    public ActivePlanView active() {
        UUID userId = CurrentUser.id();

        WorkoutPlan plan = plans.findOwned(userId).stream()
                .findFirst()
                .orElseThrow(() -> ApiException.notFound("no_active_plan",
                        "No plan adopted yet"));

        int dayCount = plan.getDaysInOrder().size();
        long trained = sessions.countByUserIdAndStartedAtGreaterThanEqual(userId, plan.getCreatedAt());
        int nextDayIndex = dayCount == 0 ? 0 : (int) (trained % dayCount);

        return new ActivePlanView(PlanView.from(plan, catalogue(plan)), nextDayIndex);
    }

    private static WorkoutPlan copyOf(WorkoutPlan template, UUID userId) {
        WorkoutPlan copy = new WorkoutPlan(
                Uuids.v7(),
                userId,
                template.getTitle(),
                template.getGoal(),
                template.getLevel(),
                template.getLocation(),
                template.getDaysPerWeek(),
                "TEMPLATE",
                false);

        for (WorkoutPlanDay day : template.getDaysInOrder()) {
            WorkoutPlanDay copyDay = new WorkoutPlanDay(
                    Uuids.v7(), day.getDayIndex(), day.getTitle(), day.getFocus());
            for (PlanExercise item : day.getExercisesInOrder()) {
                copyDay.addExercise(new PlanExercise(
                        Uuids.v7(),
                        item.getExerciseId(),
                        item.getPosition(),
                        item.getSets(),
                        item.getRepsMin(),
                        item.getRepsMax(),
                        item.getRestSeconds(),
                        item.getNotes()));
            }
            copy.addDay(copyDay);
        }
        return copy;
    }

    /** One round trip for the names: plan exercises reference the library by id only. */
    private Map<UUID, Exercise> catalogue(WorkoutPlan plan) {
        Set<UUID> ids = new HashSet<>();
        for (WorkoutPlanDay day : plan.getDays()) {
            day.getExercises().forEach(item -> ids.add(item.getExerciseId()));
        }
        return exercises.findAllById(ids).stream()
                .collect(Collectors.toMap(Exercise::getId, Function.identity()));
    }
}
