package com.mova.social.api.dto;

import java.time.Instant;
import java.util.List;

/**
 * One page of the feed. {@code nextBefore} is the cursor for the next page (the instant of the last
 * item); null when this page is the end.
 */
public record FeedView(List<FeedItemView> items, Instant nextBefore) {
}
