package com.mova.privacy.api.dto;

import com.mova.nutrition.api.dto.MealLogView;
import com.mova.nutrition.api.dto.TargetView;
import com.mova.profile.api.dto.ProfileView;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * Everything MOVA holds about one person, in a single document: the portability half of a
 * Lei 22/11 request. It is assembled on demand from the live rows, so it can never drift from
 * what the application actually knows.
 *
 * <p>Credentials are deliberately absent — a password hash is not personal data the user needs
 * back, and shipping it in a file would turn a lawful export into a leak.
 */
public record AccountExport(
        Instant generatedAt,
        Account account,
        ProfileView profile,
        Nutrition nutrition) {

    public record Account(
            UUID id,
            String email,
            String phone,
            String locale,
            String region,
            String status,
            Instant createdAt) {
    }

    public record WaterEntry(Instant loggedAt, int amountMl) {
    }

    public record Nutrition(
            List<TargetView> targets,
            List<MealLogView> meals,
            List<WaterEntry> water) {
    }
}
