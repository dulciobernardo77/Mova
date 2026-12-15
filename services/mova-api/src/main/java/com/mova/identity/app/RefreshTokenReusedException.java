package com.mova.identity.app;

import com.mova.core.error.ApiException;

/**
 * Raised when an already-rotated or revoked refresh token is presented again: either the
 * token leaked or the session family was revoked. The family revocation must be committed
 * even though the request answers 401, so {@link AuthService#refresh(String)} declares it
 * as a non-rollback exception.
 */
public class RefreshTokenReusedException extends ApiException {

    public RefreshTokenReusedException() {
        super(org.springframework.http.HttpStatus.UNAUTHORIZED,
                "refresh_token_reused",
                "Session expired. Please sign in again.");
    }
}
