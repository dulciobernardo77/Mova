package com.mova.training.domain;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;

/**
 * A training plan: a rotation of days, each with ordered exercises.
 *
 * <p>MOVA templates are shared by everyone ({@code ownerId == null}, {@code isTemplate == true}).
 * Adopting one writes a private copy for the user, so editorial changes to a template never rewrite
 * the plan somebody is following — the same reasoning that freezes macros on the diary.
 */
@Entity
@Table(name = "workout_plans")
public class WorkoutPlan {

    @Id
    private UUID id;

    /** Null for MOVA templates; the owner's id for an adopted (private) copy. */
    @Column(name = "owner_id")
    private UUID ownerId;

    @Column(nullable = false, length = 120)
    private String title;

    /** General intent: GENERAL_FITNESS | STRENGTH | FAT_LOSS | ENDURANCE. */
    @Column(nullable = false, length = 30)
    private String goal;

    @Column(nullable = false, length = 20)
    private String level;

    /** HOME | GYM. Plans are equipment-aware, like the exercise library. */
    @Column(nullable = false, length = 20)
    private String location;

    @Column(name = "days_per_week", nullable = false)
    private int daysPerWeek;

    /** TEMPLATE | AI | USER: where the plan came from. */
    @Column(nullable = false, length = 20)
    private String source;

    @Column(name = "is_template", nullable = false)
    private boolean template;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    @OneToMany(mappedBy = "plan", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.LAZY)
    private List<WorkoutPlanDay> days = new ArrayList<>();

    protected WorkoutPlan() {
        // for JPA
    }

    public WorkoutPlan(UUID id, UUID ownerId, String title, String goal, String level,
                       String location, int daysPerWeek, String source, boolean template) {
        this.id = id;
        this.ownerId = ownerId;
        this.title = title;
        this.goal = goal;
        this.level = level;
        this.location = location;
        this.daysPerWeek = daysPerWeek;
        this.source = source;
        this.template = template;
        this.createdAt = Instant.now();
        this.updatedAt = this.createdAt;
    }

    public void addDay(WorkoutPlanDay day) {
        day.attachTo(this);
        days.add(day);
    }

    /** Days ordered as the rotation runs them, never as the database returned them. */
    public List<WorkoutPlanDay> getDaysInOrder() {
        return days.stream()
                .sorted(Comparator.comparingInt(WorkoutPlanDay::getDayIndex))
                .toList();
    }

    public UUID getId() {
        return id;
    }

    public UUID getOwnerId() {
        return ownerId;
    }

    public String getTitle() {
        return title;
    }

    public String getGoal() {
        return goal;
    }

    public String getLevel() {
        return level;
    }

    public String getLocation() {
        return location;
    }

    public int getDaysPerWeek() {
        return daysPerWeek;
    }

    public String getSource() {
        return source;
    }

    public boolean isTemplate() {
        return template;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public List<WorkoutPlanDay> getDays() {
        return days;
    }
}
