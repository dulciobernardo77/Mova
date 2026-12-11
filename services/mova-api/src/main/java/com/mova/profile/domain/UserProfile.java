package com.mova.profile.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/**
 * Public-facing traits of a user plus the inputs that drive training and nutrition plans.
 * The primary key is the user id: a profile cannot exist without an account.
 */
@Entity
@Table(name = "user_profiles")
public class UserProfile {

    public enum PrimaryGoal {
        FAT_LOSS,
        MUSCLE_GAIN,
        STRENGTH,
        ENDURANCE,
        GENERAL_FITNESS
    }

    public enum ExperienceLevel {
        BEGINNER,
        INTERMEDIATE,
        ADVANCED
    }

    public enum TrainingLocation {
        HOME,
        GYM,
        OUTDOOR,
        MIXED
    }

    public enum Visibility {
        PRIVATE,
        FOLLOWERS,
        PUBLIC
    }

    @Id
    @Column(name = "user_id")
    private UUID userId;

    @Column(name = "display_name", nullable = false, length = 80)
    private String displayName;

    @Column(name = "birth_date")
    private LocalDate birthDate;

    @Column(length = 10)
    private String sex;

    @Column(name = "height_cm")
    private Double heightCm;

    @Enumerated(EnumType.STRING)
    @Column(name = "primary_goal", nullable = false, length = 30)
    private PrimaryGoal primaryGoal;

    @Enumerated(EnumType.STRING)
    @Column(name = "experience_level", nullable = false, length = 20)
    private ExperienceLevel experienceLevel;

    @Enumerated(EnumType.STRING)
    @Column(name = "training_location", nullable = false, length = 20)
    private TrainingLocation trainingLocation;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 10)
    private Visibility visibility;

    @Column(name = "avatar_url")
    private String avatarUrl;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;

    protected UserProfile() {
        // for JPA
    }

    public static UserProfile create(UUID userId, String displayName, Instant now) {
        UserProfile profile = new UserProfile();
        profile.userId = userId;
        profile.displayName = displayName == null ? "Atleta MOVA" : displayName;
        profile.primaryGoal = PrimaryGoal.GENERAL_FITNESS;
        profile.experienceLevel = ExperienceLevel.BEGINNER;
        profile.trainingLocation = TrainingLocation.HOME;
        profile.visibility = Visibility.PRIVATE;
        profile.createdAt = now;
        profile.updatedAt = now;
        return profile;
    }

    public void update(String displayName, LocalDate birthDate, String sex, Double heightCm,
                       PrimaryGoal primaryGoal, ExperienceLevel experienceLevel,
                       TrainingLocation trainingLocation, Visibility visibility, Instant now) {
        if (displayName != null) {
            this.displayName = displayName;
        }
        if (birthDate != null) {
            this.birthDate = birthDate;
        }
        if (sex != null) {
            this.sex = sex;
        }
        if (heightCm != null) {
            this.heightCm = heightCm;
        }
        if (primaryGoal != null) {
            this.primaryGoal = primaryGoal;
        }
        if (experienceLevel != null) {
            this.experienceLevel = experienceLevel;
        }
        if (trainingLocation != null) {
            this.trainingLocation = trainingLocation;
        }
        if (visibility != null) {
            this.visibility = visibility;
        }
        this.updatedAt = now;
    }

    public UUID getUserId() {
        return userId;
    }

    public String getDisplayName() {
        return displayName;
    }

    public LocalDate getBirthDate() {
        return birthDate;
    }

    public String getSex() {
        return sex;
    }

    public Double getHeightCm() {
        return heightCm;
    }

    public PrimaryGoal getPrimaryGoal() {
        return primaryGoal;
    }

    public ExperienceLevel getExperienceLevel() {
        return experienceLevel;
    }

    public TrainingLocation getTrainingLocation() {
        return trainingLocation;
    }

    public Visibility getVisibility() {
        return visibility;
    }

    public String getAvatarUrl() {
        return avatarUrl;
    }
}
