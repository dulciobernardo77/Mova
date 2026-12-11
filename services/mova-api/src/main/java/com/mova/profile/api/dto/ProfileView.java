package com.mova.profile.api.dto;

import com.mova.profile.domain.UserProfile;
import java.time.LocalDate;
import java.util.UUID;

public record ProfileView(
        UUID userId,
        String displayName,
        LocalDate birthDate,
        String sex,
        Double heightCm,
        UserProfile.PrimaryGoal primaryGoal,
        UserProfile.ExperienceLevel experienceLevel,
        UserProfile.TrainingLocation trainingLocation,
        UserProfile.Visibility visibility,
        String avatarUrl) {

    public static ProfileView from(UserProfile profile) {
        return new ProfileView(
                profile.getUserId(),
                profile.getDisplayName(),
                profile.getBirthDate(),
                profile.getSex(),
                profile.getHeightCm(),
                profile.getPrimaryGoal(),
                profile.getExperienceLevel(),
                profile.getTrainingLocation(),
                profile.getVisibility(),
                profile.getAvatarUrl());
    }
}
