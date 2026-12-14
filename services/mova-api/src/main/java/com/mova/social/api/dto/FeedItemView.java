package com.mova.social.api.dto;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * One workout in the feed: the session totals plus who did it and how many people congratulated it.
 *
 * <p>The exercise names come resolved from the library so the card can say "Agachamento livre" without
 * the client joining ids to a catalogue page it may not have cached.
 */
public record FeedItemView(
        UUID id,
        UUID authorId,
        String authorName,
        String authorAvatarUrl,
        Instant startedAt,
        Integer perceivedEffort,
        String notes,
        int setCount,
        int totalReps,
        double volumeKg,
        List<String> exercises,
        long kudos,
        boolean kudosByMe) {
}
