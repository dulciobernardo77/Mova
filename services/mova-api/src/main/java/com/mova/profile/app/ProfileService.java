package com.mova.profile.app;

import com.mova.core.error.ApiException;
import com.mova.identity.events.UserRegisteredEvent;
import com.mova.profile.api.dto.ProfileView;
import com.mova.profile.api.dto.UpdateProfileRequest;
import com.mova.profile.domain.UserProfile;
import com.mova.profile.domain.UserProfileRepository;
import java.time.Clock;
import java.time.Instant;
import java.util.UUID;
import org.springframework.context.event.EventListener;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ProfileService {

    private final UserProfileRepository profiles;
    private final Clock clock;

    public ProfileService(UserProfileRepository profiles, Clock clock) {
        this.profiles = profiles;
        this.clock = clock;
    }

    /**
     * Every new account gets a profile immediately, so the client never has to handle a
     * "user exists but profile does not" state.
     */
    @EventListener
    @Transactional
    public void onUserRegistered(UserRegisteredEvent event) {
        if (!profiles.existsById(event.userId())) {
            profiles.save(UserProfile.create(event.userId(), event.displayName(), event.occurredAt()));
        }
    }

    @Transactional
    public UserProfile getOrCreate(UUID userId) {
        return profiles.findById(userId)
                .orElseGet(() -> profiles.save(
                        UserProfile.create(userId, null, clock.instant())));
    }

    @Transactional
    public ProfileView get(UUID userId) {
        return ProfileView.from(getOrCreate(userId));
    }

    @Transactional
    public ProfileView update(UUID userId, UpdateProfileRequest request) {
        UserProfile profile = getOrCreate(userId);
        Instant now = clock.instant();
        profile.update(
                request.displayName(),
                request.birthDate(),
                request.sex(),
                request.heightCm(),
                request.primaryGoal(),
                request.experienceLevel(),
                request.trainingLocation(),
                request.visibility(),
                now);
        return ProfileView.from(profile);
    }

    @Transactional(readOnly = true)
    public UserProfile require(UUID userId) {
        return profiles.findById(userId)
                .orElseThrow(() -> ApiException.notFound("profile_not_found", "Profile not found"));
    }
}
