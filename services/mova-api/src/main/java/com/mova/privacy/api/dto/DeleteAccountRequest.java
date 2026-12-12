package com.mova.privacy.api.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

/**
 * Erasure is irreversible, so the caller re-authenticates with the password instead of relying on
 * a bearer token that may have been lifted from an unlocked phone.
 */
public record DeleteAccountRequest(
        @NotBlank(message = "password is required")
        @Size(max = 200, message = "password is too long")
        String password) {
}
