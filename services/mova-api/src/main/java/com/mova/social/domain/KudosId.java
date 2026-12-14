package com.mova.social.domain;

import java.io.Serializable;
import java.util.Objects;
import java.util.UUID;

/** Composite key of {@link SessionKudos}: which workout and who congratulated it. */
public class KudosId implements Serializable {

    private UUID sessionId;

    private UUID userId;

    public KudosId() {
        // for JPA
    }

    public KudosId(UUID sessionId, UUID userId) {
        this.sessionId = sessionId;
        this.userId = userId;
    }

    @Override
    public boolean equals(Object other) {
        if (this == other) {
            return true;
        }
        if (!(other instanceof KudosId that)) {
            return false;
        }
        return Objects.equals(sessionId, that.sessionId)
                && Objects.equals(userId, that.userId);
    }

    @Override
    public int hashCode() {
        return Objects.hash(sessionId, userId);
    }
}
