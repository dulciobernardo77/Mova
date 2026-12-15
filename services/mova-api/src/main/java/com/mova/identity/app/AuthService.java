package com.mova.identity.app;

import com.mova.core.config.DefaultsProperties;
import com.mova.core.error.ApiException;
import com.mova.core.security.JwtService;
import com.mova.core.util.PhoneNumbers;
import com.mova.core.util.Text;
import com.mova.identity.api.dto.AuthResponse;
import com.mova.identity.api.dto.LoginRequest;
import com.mova.identity.api.dto.RegisterRequest;
import com.mova.identity.domain.RefreshToken;
import com.mova.identity.domain.RefreshTokenRepository;
import com.mova.identity.domain.User;
import com.mova.identity.domain.UserRepository;
import com.mova.identity.events.UserRegisteredEvent;
import java.time.Clock;
import java.time.Instant;
import java.util.Locale;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Authentication use cases: register, login, refresh (with rotation) and logout.
 */
@Service
public class AuthService {

    private static final String BASE_SCOPE = "user";

    private final UserRepository users;
    private final RefreshTokenRepository refreshTokens;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final ApplicationEventPublisher events;
    private final DefaultsProperties defaults;
    private final Clock clock;

    public AuthService(UserRepository users,
                       RefreshTokenRepository refreshTokens,
                       PasswordEncoder passwordEncoder,
                       JwtService jwtService,
                       ApplicationEventPublisher events,
                       DefaultsProperties defaults,
                       Clock clock) {
        this.users = users;
        this.refreshTokens = refreshTokens;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.events = events;
        this.defaults = defaults;
        this.clock = clock;
    }

    @Transactional
    public AuthResponse register(RegisterRequest request) {
        String email = normalizeEmail(request.email());
        if (users.existsByEmail(email)) {
            throw ApiException.conflict("email_taken", "An account with this email already exists");
        }

        String phone = PhoneNumbers.normalize(request.phone(), PhoneNumbers.ANGOLA);
        if (phone != null && users.existsByPhoneE164(phone)) {
            throw ApiException.conflict("phone_taken", "An account with this phone number already exists");
        }

        Instant now = clock.instant();
        User user = User.register(
                email,
                passwordEncoder.encode(request.password()),
                phone,
                defaults.locale(),
                defaults.region(),
                now);
        users.save(user);

        events.publishEvent(new UserRegisteredEvent(
                user.getId(), user.getEmail(), Text.trimToNull(request.displayName()), now));

        return issueSession(user, null, now);
    }

    @Transactional
    public AuthResponse login(LoginRequest request) {
        String email = normalizeEmail(request.email());
        User user = users.findByEmail(email).orElse(null);

        // Same response for "unknown email" and "wrong password" to avoid account enumeration.
        if (user == null || !passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            throw ApiException.unauthorized("invalid_credentials", "Invalid email or password");
        }
        if (!user.isActive()) {
            throw ApiException.forbidden("account_inactive", "This account is not active");
        }
        return issueSession(user, null, clock.instant());
    }

    /**
     * Rotates the refresh token. The lookup takes a row lock so two simultaneous calls with
     * the same token cannot both succeed; the second one sees it revoked and triggers reuse
     * detection. Reuse detection revokes the descendants of that token and must commit even
     * though the caller receives 401, hence {@code noRollbackFor}.
     */
    @Transactional(noRollbackFor = RefreshTokenReusedException.class)
    public AuthResponse refresh(String rawRefreshToken) {
        String hash = JwtService.hash(rawRefreshToken);
        RefreshToken stored = refreshTokens.findByTokenHashForUpdate(hash)
                .orElseThrow(() -> ApiException.unauthorized(
                        "invalid_refresh_token", "Refresh token is not valid"));

        Instant now = clock.instant();

        if (stored.getRevokedAt() != null) {
            // A rotated token was presented again: assume the token leaked and kill the
            // session family (the chain of replacements issued from this token).
            revokeFamily(stored, now);
            throw new RefreshTokenReusedException();
        }
        if (!stored.isUsableAt(now)) {
            throw ApiException.unauthorized(
                    "refresh_token_expired", "Session expired. Please sign in again.");
        }

        User user = users.findById(stored.getUserId())
                .orElseThrow(() -> ApiException.unauthorized(
                        "invalid_refresh_token", "Refresh token is not valid"));

        return issueSession(user, stored, now);
    }

    @Transactional
    public void logout(String rawRefreshToken) {
        refreshTokens.findByTokenHash(JwtService.hash(rawRefreshToken))
                .ifPresent(token -> token.revoke(clock.instant(), null));
    }

    /**
     * Revokes every still-active token that descends from {@code root} through the
     * {@code replaced_by} chain, leaving other sessions of the same user untouched.
     */
    private void revokeFamily(RefreshToken root, Instant now) {
        UUID nextId = root.getReplacedBy();
        while (nextId != null) {
            RefreshToken next = refreshTokens.findById(nextId).orElse(null);
            if (next == null) {
                return;
            }
            UUID following = next.getReplacedBy();
            next.revoke(now, following);
            nextId = following;
        }
    }

    private AuthResponse issueSession(User user, RefreshToken current, Instant now) {
        JwtService.AccessToken access = jwtService.issueAccessToken(
                user.getId(), user.getEmail(), user.getRegion(), BASE_SCOPE);

        String rawRefresh = jwtService.newRefreshToken();
        Instant refreshExpiry = jwtService.refreshTokenExpiry();
        RefreshToken next = RefreshToken.issue(
                user.getId(), JwtService.hash(rawRefresh), refreshExpiry, now);
        refreshTokens.save(next);

        if (current != null) {
            current.revoke(now, next.getId());
        }

        return new AuthResponse(
                new AuthResponse.UserView(
                        user.getId(),
                        user.getEmail(),
                        user.getPhoneE164(),
                        user.getLocale(),
                        user.getRegion()),
                new AuthResponse.TokenView(
                        access.value(),
                        access.expiresAt(),
                        rawRefresh,
                        refreshExpiry,
                        "Bearer"));
    }

    private String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }
}
