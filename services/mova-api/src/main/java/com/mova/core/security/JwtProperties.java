package com.mova.core.security;

import java.time.Duration;
import org.springframework.boot.context.properties.ConfigurationProperties;

/**
 * JWT configuration. The secret is intentionally provided as plain UTF-8 text (minimum
 * 32 characters) so that local development stays simple; production must supply
 * {@code MOVA_JWT_SECRET} from a secret manager.
 */
@ConfigurationProperties(prefix = "mova.security.jwt")
public record JwtProperties(
        String secret,
        Duration accessTokenTtl,
        Duration refreshTokenTtl,
        String issuer) {
}
