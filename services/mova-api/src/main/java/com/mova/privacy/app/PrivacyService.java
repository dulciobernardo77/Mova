package com.mova.privacy.app;

import com.mova.core.error.ApiException;
import com.mova.identity.domain.RefreshTokenRepository;
import com.mova.identity.domain.User;
import com.mova.identity.domain.UserRepository;
import com.mova.nutrition.api.dto.MealLogView;
import com.mova.nutrition.api.dto.TargetView;
import com.mova.nutrition.domain.MealLogRepository;
import com.mova.nutrition.domain.NutritionTargetRepository;
import com.mova.nutrition.domain.WaterLogRepository;
import com.mova.privacy.api.dto.AccountExport;
import com.mova.profile.api.dto.ProfileView;
import com.mova.profile.domain.UserProfileRepository;
import java.time.Clock;
import java.util.UUID;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Data-subject rights: export and erasure, the duties a Lei 22/11 request creates.
 *
 * <p>This is the one place allowed to read across every module, because an export has to be
 * complete and an erasure has to be total. It only reads stored rows and applies no business
 * rules of its own, so each module stays the owner of its own semantics.
 */
@Service
public class PrivacyService {

    private final UserRepository users;
    private final RefreshTokenRepository refreshTokens;
    private final UserProfileRepository profiles;
    private final MealLogRepository meals;
    private final WaterLogRepository waterLogs;
    private final NutritionTargetRepository targets;
    private final PasswordEncoder passwordEncoder;
    private final Clock clock;

    public PrivacyService(UserRepository users,
                          RefreshTokenRepository refreshTokens,
                          UserProfileRepository profiles,
                          MealLogRepository meals,
                          WaterLogRepository waterLogs,
                          NutritionTargetRepository targets,
                          PasswordEncoder passwordEncoder,
                          Clock clock) {
        this.users = users;
        this.refreshTokens = refreshTokens;
        this.profiles = profiles;
        this.meals = meals;
        this.waterLogs = waterLogs;
        this.targets = targets;
        this.passwordEncoder = passwordEncoder;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public AccountExport export(UUID userId) {
        User user = require(userId);

        return new AccountExport(
                clock.instant(),
                new AccountExport.Account(
                        user.getId(),
                        user.getEmail(),
                        user.getPhoneE164(),
                        user.getLocale(),
                        user.getRegion(),
                        user.getStatus().name(),
                        user.getCreatedAt()),
                profiles.findById(userId).map(ProfileView::from).orElse(null),
                new AccountExport.Nutrition(
                        targets.findAllByUserIdOrderByEffectiveFromAsc(userId).stream()
                                .map(TargetView::from)
                                .toList(),
                        meals.findAllByUserIdOrderByLoggedAtAsc(userId).stream()
                                .map(MealLogView::from)
                                .toList(),
                        waterLogs.findAllByUserIdOrderByLoggedAtAsc(userId).stream()
                                .map(log -> new AccountExport.WaterEntry(log.getLoggedAt(), log.getAmountMl()))
                                .toList()));
    }

    /**
     * Irreversible erasure of the account and everything hanging off it.
     *
     * <p>Rows are removed from the leaves upwards instead of trusting {@code ON DELETE CASCADE}:
     * the guarantee then holds on any database and any future table that forgets the constraint.
     * Consent records go with the account too — the proof of consent only has value while the
     * processing it authorises exists.
     */
    @Transactional
    public void erase(UUID userId, String password) {
        User user = require(userId);
        if (!passwordEncoder.matches(password, user.getPasswordHash())) {
            throw ApiException.unauthorized("invalid_credentials", "Password does not match");
        }

        refreshTokens.deleteAll(refreshTokens.findAllByUserId(userId));
        meals.deleteAll(meals.findAllByUserIdOrderByLoggedAtAsc(userId));
        waterLogs.deleteAll(waterLogs.findAllByUserIdOrderByLoggedAtAsc(userId));
        targets.deleteAll(targets.findAllByUserIdOrderByEffectiveFromAsc(userId));
        if (profiles.existsById(userId)) {
            profiles.deleteById(userId);
        }
        users.delete(user);
    }

    private User require(UUID userId) {
        return users.findById(userId)
                .orElseThrow(() -> ApiException.notFound("user_not_found", "User not found"));
    }
}
