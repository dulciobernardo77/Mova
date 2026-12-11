package com.mova.core.security;

import com.mova.core.error.ApiException;
import java.util.UUID;
import org.springframework.security.authentication.AnonymousAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

/**
 * Access point to the authenticated principal. The JWT {@code sub} claim holds the user id,
 * so this is the only place the rest of the code should ask "who is calling?".
 */
public final class CurrentUser {

    private CurrentUser() {
    }

    public static UUID id() {
        UUID id = idOrNull();
        if (id == null) {
            throw ApiException.unauthorized("unauthorized", "Authentication is required");
        }
        return id;
    }

    public static UUID idOrNull() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || !authentication.isAuthenticated()
                || authentication instanceof AnonymousAuthenticationToken) {
            return null;
        }
        try {
            return UUID.fromString(authentication.getName());
        } catch (IllegalArgumentException | NullPointerException ex) {
            return null;
        }
    }

}
