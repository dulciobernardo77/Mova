package com.mova.identity.events;

import java.time.Instant;
import java.util.UUID;

/**
 * Published when a new account is created. Other modules (profile, gamification, notifications)
 * react to it instead of the identity module reaching into their data.
 */
public record UserRegisteredEvent(UUID userId, String email, String displayName, Instant occurredAt) {
}
