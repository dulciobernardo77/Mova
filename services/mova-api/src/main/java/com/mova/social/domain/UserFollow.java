package com.mova.social.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.IdClass;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/**
 * One directed edge of the follow graph.
 *
 * <p>The primary key is the pair: following twice is the same edge, which is what makes the
 * endpoint idempotent without a lookup-then-insert race. Self-following is rejected by the
 * service and by a check constraint.
 */
@Entity
@Table(name = "user_follows")
@IdClass(FollowId.class)
public class UserFollow {

    @Id
    @Column(name = "follower_id", nullable = false)
    private UUID followerId;

    @Id
    @Column(name = "followee_id", nullable = false)
    private UUID followeeId;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected UserFollow() {
        // for JPA
    }

    public UserFollow(UUID followerId, UUID followeeId, Instant createdAt) {
        this.followerId = followerId;
        this.followeeId = followeeId;
        this.createdAt = createdAt;
    }

    public UUID getFollowerId() {
        return followerId;
    }

    public UUID getFolloweeId() {
        return followeeId;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
