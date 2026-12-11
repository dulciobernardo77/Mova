package com.mova.profile.api.dto;

import com.mova.profile.domain.UserProfile;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Past;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.LocalDate;

/**
 * Partial update: null means "leave unchanged".
 */
public record UpdateProfileRequest(
        @Size(min = 2, max = 80) String displayName,
        @Past LocalDate birthDate,
        @Pattern(regexp = "(?i)male|female|other", message = "must be male, female or other") String sex,
        @DecimalMin(value = "80.0", message = "must be at least 80 cm")
        @DecimalMax(value = "250.0", message = "must be at most 250 cm") Double heightCm,
        UserProfile.PrimaryGoal primaryGoal,
        UserProfile.ExperienceLevel experienceLevel,
        UserProfile.TrainingLocation trainingLocation,
        UserProfile.Visibility visibility) {
}
