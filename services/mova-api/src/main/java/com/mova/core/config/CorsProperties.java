package com.mova.core.config;

import java.util.Arrays;
import java.util.List;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * Browser origins allowed to call the API.
 *
 * <p>The mobile clients do not use CORS, so the list is empty by default and every cross-origin
 * request is refused: a web console or a future PWA has to be added explicitly through
 * {@code MOVA_CORS_ALLOWED_ORIGINS}. Wildcards are not supported on purpose — an origin allow-list
 * that accepts anything protects nothing.
 */
@ConfigurationProperties(prefix = "mova.cors")
public record CorsProperties(String allowedOrigins) {

    public List<String> origins() {
        if (allowedOrigins == null || allowedOrigins.isBlank()) {
            return List.of();
        }
        return Arrays.stream(allowedOrigins.split(","))
                .map(String::trim)
                .filter(origin -> !origin.isEmpty())
                .toList();
    }
}
