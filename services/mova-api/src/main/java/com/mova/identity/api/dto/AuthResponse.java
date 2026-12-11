package com.mova.identity.api.dto;

import java.time.Instant;
import java.util.UUID;

/**
 * Session payload returned by register/login/refresh. The client keeps the access token in
 * memory (or short-lived secure storage) and the refresh token in the platform keystore.
 */
public record AuthResponse(UserView user, TokenView tokens) {

    public record UserView(
            UUID id,
            String email,
            String phone,
            String locale,
            String region) {
    }

    public record TokenView(
            String accessToken,
            Instant accessTokenExpiresAt,
            String refreshToken,
            Instant refreshTokenExpiresAt,
            String tokenType) {
    }
}
