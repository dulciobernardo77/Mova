package com.mova.training.api.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * One workout as the device saw it.
 *
 * <p>{@code startedAt} is kept from the client so an offline session lands on the day it was
 * performed, not when it synced. The set order in the list is the order on the floor; the server
 * assigns {@code setIndex} from it instead of trusting a second numbering that could disagree.
 */
public record LogSessionRequest(
        @NotNull(message = "clientId is required")
        UUID clientId,

        Instant startedAt,

        Instant finishedAt,

        @Min(value = 1, message = "must be between 1 and 10")
        @Max(value = 10, message = "must be between 1 and 10")
        Integer perceivedEffort,

        @Size(max = 400, message = "notes must have at most 400 characters")
        String notes,

        /**
         * The plan day this workout followed, when the user started it from the plan. Metadata only:
         * an unknown or stale day never rejects the workout, because the queue may deliver a
         * session whose plan was replaced while the phone was offline.
         */
        UUID planDayId,

        @NotEmpty(message = "at least one set is required")
        @Size(max = 100, message = "at most 100 sets per session")
        List<@Valid SetItem> sets) {

    public record SetItem(
            @NotNull(message = "exerciseId is required")
            UUID exerciseId,

            @NotNull(message = "reps is required")
            @Min(value = 1, message = "must be between 1 and 1000")
            @Max(value = 1000, message = "must be between 1 and 1000")
            Integer reps,

            @DecimalMin(value = "0.0", message = "must not be negative")
            @DecimalMax(value = "2000.0", message = "must be at most 2000 kg")
            Double weightKg,

            @DecimalMin(value = "0.0", message = "must be between 0 and 10")
            @DecimalMax(value = "10.0", message = "must be between 0 and 10")
            Double rpe) {
    }
}
