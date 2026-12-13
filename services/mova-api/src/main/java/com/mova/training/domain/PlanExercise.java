package com.mova.training.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.util.UUID;

/**
 * The prescription of one exercise inside a plan day: how many sets, the rep range to aim for and
 * the rest between sets. Load is deliberately absent — weight is earned in the session log, not
 * prescribed before the user ever touched the bar.
 */
@Entity
@Table(name = "workout_plan_exercises")
public class PlanExercise {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "plan_day_id", nullable = false)
    private WorkoutPlanDay day;

    @Column(name = "exercise_id", nullable = false)
    private UUID exerciseId;

    /** 0-based execution order inside the day. */
    @Column(nullable = false)
    private int position;

    @Column(nullable = false)
    private int sets;

    @Column(name = "reps_min", nullable = false)
    private int repsMin;

    @Column(name = "reps_max", nullable = false)
    private int repsMax;

    @Column(name = "rest_seconds", nullable = false)
    private int restSeconds;

    @Column(length = 200)
    private String notes;

    protected PlanExercise() {
        // for JPA
    }

    public PlanExercise(UUID id, UUID exerciseId, int position, int sets, int repsMin, int repsMax,
                        int restSeconds, String notes) {
        this.id = id;
        this.exerciseId = exerciseId;
        this.position = position;
        this.sets = sets;
        this.repsMin = repsMin;
        this.repsMax = repsMax;
        this.restSeconds = restSeconds;
        this.notes = notes;
    }

    void attachTo(WorkoutPlanDay day) {
        this.day = day;
    }

    public UUID getId() {
        return id;
    }

    public WorkoutPlanDay getDay() {
        return day;
    }

    public UUID getExerciseId() {
        return exerciseId;
    }

    public int getPosition() {
        return position;
    }

    public int getSets() {
        return sets;
    }

    public int getRepsMin() {
        return repsMin;
    }

    public int getRepsMax() {
        return repsMax;
    }

    public int getRestSeconds() {
        return restSeconds;
    }

    public String getNotes() {
        return notes;
    }
}
