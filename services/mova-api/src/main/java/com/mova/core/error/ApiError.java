package com.mova.core.error;

import com.fasterxml.jackson.annotation.JsonInclude;
import java.time.Instant;
import java.util.List;

/**
 * Canonical error envelope returned by every endpoint.
 *
 * <pre>
 * {
 *   "timestamp": "2026-12-11T10:00:00Z",
 *   "status": 400,
 *   "code": "validation_failed",
 *   "message": "Request validation failed",
 *   "fieldErrors": [{"field": "email", "message": "must be a well-formed email address"}],
 *   "path": "/api/v1/auth/register"
 * }
 * </pre>
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
public record ApiError(
        Instant timestamp,
        int status,
        String code,
        String message,
        List<FieldError> fieldErrors,
        String path) {

    public record FieldError(String field, String message) {
    }

    public static ApiError of(int status, String code, String message, String path) {
        return new ApiError(Instant.now(), status, code, message, null, path);
    }
}
