package com.mova.training.domain;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.hibernate.annotations.BatchSize;

/** One day of a plan (e.g. "Dia B - Puxar"), with its exercises in execution order. */
@Entity
@Table(name = "workout_plan_days")
public class WorkoutPlanDay {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "plan_id", nullable = false)
    private WorkoutPlan plan;

    /** 0-based position in the rotation. */
    @Column(name = "day_index", nullable = false)
    private int dayIndex;

    @Column(nullable = false, length = 80)
    private String title;

    /** Main muscle group of the day, for the one-line summary. */
    @Column(length = 40)
    private String focus;

    /**
     * Loaded on first touch, batched across the days of the plan: a single fetch of plan + days +
     * exercises is impossible in Hibernate (two bags in one join), and one query per day would
     * punish every plan read.
     */
    @BatchSize(size = 20)
    @OneToMany(mappedBy = "day", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.LAZY)
    private List<PlanExercise> exercises = new ArrayList<>();

    protected WorkoutPlanDay() {
        // for JPA
    }

    public WorkoutPlanDay(UUID id, int dayIndex, String title, String focus) {
        this.id = id;
        this.dayIndex = dayIndex;
        this.title = title;
        this.focus = focus;
    }

    void attachTo(WorkoutPlan plan) {
        this.plan = plan;
    }

    public void addExercise(PlanExercise exercise) {
        exercise.attachTo(this);
        exercises.add(exercise);
    }

    public List<PlanExercise> getExercisesInOrder() {
        return exercises.stream()
                .sorted(Comparator.comparingInt(PlanExercise::getPosition))
                .toList();
    }

    public UUID getId() {
        return id;
    }

    public WorkoutPlan getPlan() {
        return plan;
    }

    public int getDayIndex() {
        return dayIndex;
    }

    public String getTitle() {
        return title;
    }

    public String getFocus() {
        return focus;
    }

    public List<PlanExercise> getExercises() {
        return exercises;
    }
}
