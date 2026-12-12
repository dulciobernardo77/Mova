package com.mova.training.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

/**
 * Exercise from the MOVA library. Content is intentionally equipment-aware
 * ({@code equipment = NONE} means "can be done at home with body weight only"), because most
 * of the target market trains at home or with improvised loads.
 */
@Entity
@Table(name = "exercises")
public class Exercise {

    @Id
    private UUID id;

    @Column(nullable = false, length = 120)
    private String name;

    /** Lower-cased, accent-free copy of {@link #name}; see {@code Text.normalize}. */
    @Column(name = "name_normalized", nullable = false, length = 120)
    private String nameNormalized;

    @Column(nullable = false, unique = true, length = 140)
    private String slug;

    @Column(name = "muscle_group", nullable = false, length = 30)
    private String muscleGroup;

    @Column(nullable = false, length = 30)
    private String equipment;

    @Column(nullable = false, length = 20)
    private String difficulty;

    @Column(name = "is_unilateral", nullable = false)
    private boolean unilateral;

    @Column(columnDefinition = "text")
    private String instructions;

    @Column(name = "demo_video_url")
    private String demoVideoUrl;

    protected Exercise() {
        // for JPA
    }

    public UUID getId() {
        return id;
    }

    public String getName() {
        return name;
    }

    public String getNameNormalized() {
        return nameNormalized;
    }

    public String getSlug() {
        return slug;
    }

    public String getMuscleGroup() {
        return muscleGroup;
    }

    public String getEquipment() {
        return equipment;
    }

    public String getDifficulty() {
        return difficulty;
    }

    public boolean isUnilateral() {
        return unilateral;
    }

    public String getInstructions() {
        return instructions;
    }

    public String getDemoVideoUrl() {
        return demoVideoUrl;
    }
}
