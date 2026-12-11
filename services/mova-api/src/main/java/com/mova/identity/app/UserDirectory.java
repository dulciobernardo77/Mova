package com.mova.identity.app;

import com.mova.core.error.ApiException;
import com.mova.identity.domain.User;
import com.mova.identity.domain.UserRepository;
import java.time.Instant;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Read-only view of accounts for other modules. Keeps the identity module in control of what
 * is exposed, instead of letting neighbours query {@code UserRepository} directly.
 */
@Service
public class UserDirectory {

    private final UserRepository users;

    public UserDirectory(UserRepository users) {
        this.users = users;
    }

    @Transactional(readOnly = true)
    public UserSummary require(UUID userId) {
        return users.findById(userId)
                .map(UserDirectory::toSummary)
                .orElseThrow(() -> ApiException.notFound("user_not_found", "User not found"));
    }

    private static UserSummary toSummary(User user) {
        return new UserSummary(
                user.getId(),
                user.getEmail(),
                user.getPhoneE164(),
                user.getLocale(),
                user.getRegion(),
                user.getCreatedAt());
    }

    public record UserSummary(
            UUID id,
            String email,
            String phone,
            String locale,
            String region,
            Instant createdAt) {
    }
}
