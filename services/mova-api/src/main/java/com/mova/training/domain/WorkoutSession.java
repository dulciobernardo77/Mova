package com.mova.training.domain;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.hibernate.annotations.BatchSize;

/**
 * One workout the user performed, with its sets.
 *
 * <p>{@code clientId} is generated on the device: the unique index on (user_id, client_id) makes
 * the write idempotent, so a session logged without signal and replayed hours later cannot count
 * twice. {@code startedAt} is frozen at logging time for the same reason the diary freezes
 * {@code loggedAt}: the session belongs to the day the user trained, not to the day the queue
 * drained.
 */
@Entity
@Table(name = "workout_sessions",
        uniqueConstraints = @UniqueConstraint(name = "ux_workout_sessions_client",
                columnNames = {"user_id", "client_id"}))
public class WorkoutSession {

    @Id
    private UUID id;

    @Column(name = "user_id", nullable = false)
    private UUID userId;

    /** Set when the session follows one day of a plan; ad-hoc sessions leave it null. */
    @Column(name = "plan_day_id")
    private UUID planDayId;

    @Column(name = "started_at", nullable = false)
    private Instant startedAt;

    @Column(name = "finished_at")
    private Instant finishedAt;

    /** Self-reported effort, 1..10; null while the session is still open or the user skipped it. */
    @Column(name = "perceived_effort")
    private Integer perceivedEffort;

    @Column(length = 400)
    private String notes;

    @Column(name = "client_id", nullable = false)
    private UUID clientId;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    /**
     * Batched on first touch: the feed reads many sessions at once and one query per session would
     * punish the page, while a fetch join would break the feed's row limit.
     */
    @BatchSize(size = 50)
    @OneToMany(mappedBy = "session", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.LAZY)
    private List<WorkoutSet> sets = new ArrayList<>();

    protected WorkoutSession() {
        // for JPA
    }

    public WorkoutSession(UUID id, UUID userId, Instant startedAt, Instant finishedAt,
                          Integer perceivedEffort, String notes, UUID clientId) {
        this.id = id;
        this.userId = userId;
        this.startedAt = startedAt;
        this.finishedAt = finishedAt;
        this.perceivedEffort = perceivedEffort;
        this.notes = notes;
        this.clientId = clientId;
        this.createdAt = Instant.now();
    }

    public void addSet(WorkoutSet set) {
        set.attachTo(this);
        sets.add(set);
    }

    /** Records that the session followed one day of a plan; the service only passes ids it owns. */
    public void followsPlanDay(UUID planDayId) {
        this.planDayId = planDayId;
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return userId;
    }

    public UUID getPlanDayId() {
        return planDayId;
    }

    public Instant getStartedAt() {
        return startedAt;
    }

    public Instant getFinishedAt() {
        return finishedAt;
    }

    public Integer getPerceivedEffort() {
        return perceivedEffort;
    }

    public String getNotes() {
        return notes;
    }

    public UUID getClientId() {
        return clientId;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public List<WorkoutSet> getSets() {
        return sets;
    }
}
