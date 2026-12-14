package com.mova.social.domain;

import java.io.Serializable;
import java.util.Objects;
import java.util.UUID;

/** Composite key of {@link UserFollow}: who follows whom. */
public class FollowId implements Serializable {

    private UUID followerId;

    private UUID followeeId;

    public FollowId() {
        // for JPA
    }

    public FollowId(UUID followerId, UUID followeeId) {
        this.followerId = followerId;
        this.followeeId = followeeId;
    }

    @Override
    public boolean equals(Object other) {
        if (this == other) {
            return true;
        }
        if (!(other instanceof FollowId that)) {
            return false;
        }
        return Objects.equals(followerId, that.followerId)
                && Objects.equals(followeeId, that.followeeId);
    }

    @Override
    public int hashCode() {
        return Objects.hash(followerId, followeeId);
    }
}
