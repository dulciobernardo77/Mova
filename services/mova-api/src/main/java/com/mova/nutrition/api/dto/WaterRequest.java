package com.mova.nutrition.api.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.UUID;

public record WaterRequest(
        @NotNull(message = "clientId is required") UUID clientId,
        @NotNull(message = "amountMl is required")
        @Min(value = 50, message = "must be at least 50 ml")
        @Max(value = 3000, message = "must be at most 3000 ml")
        Integer amountMl,
        Instant loggedAt) {
}
