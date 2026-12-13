package com.mova.training.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/**
 * One set of one exercise inside a session.
 *
 * <p>The row references the exercise by id only; the name and muscle group are read from the
 * catalogue when the session is displayed, so re-curated copy stays fresh. A set is immutable
 * history: correcting a catalogue exercise must not rewrite what the user lifted.
 */
@Entity
@Table(name = "workout_sets")
public class WorkoutSet {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "session_id", nullable = false)
    private WorkoutSession session;

    @Column(name = "exercise_id", nullable = false)
    private UUID exerciseId;

    /** 1-based position inside the session, derived from the request order. */
    @Column(name = "set_index", nullable = false)
    private int setIndex;

    @Column(nullable = false)
    private int reps;

    @Column(name = "weight_kg", nullable = false)
    private double weightKg;

    /** Optional reps-in-reserve rating, 0..10; null when the user does not track it. */
    @Column
    private Double rpe;

    @Column(name = "completed_at", nullable = false)
    private Instant completedAt;

    protected WorkoutSet() {
        // for JPA
    }

    public WorkoutSet(UUID id, UUID exerciseId, int setIndex, int reps, double weightKg, Double rpe) {
        this.id = id;
        this.exerciseId = exerciseId;
        this.setIndex = setIndex;
        this.reps = reps;
        this.weightKg = weightKg;
        this.rpe = rpe;
        this.completedAt = Instant.now();
    }

    void attachTo(WorkoutSession session) {
        this.session = session;
    }

    public UUID getId() {
        return id;
    }

    public UUID getExerciseId() {
        return exerciseId;
    }

    public int getSetIndex() {
        return setIndex;
    }

    public int getReps() {
        return reps;
    }

    public double getWeightKg() {
        return weightKg;
    }

    public Double getRpe() {
        return rpe;
    }

    public Instant getCompletedAt() {
        return completedAt;
    }
}
