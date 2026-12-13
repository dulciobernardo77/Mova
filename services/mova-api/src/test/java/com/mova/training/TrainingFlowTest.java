package com.mova.training;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

/**
 * Workout logging end to end: log with catalogue exercises, replay the same clientId, read the
 * day totals, reject unknown exercises and incoherent numbers. Runs on H2 (Flyway is disabled for
 * tests, so catalogue rows are inserted here).
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class TrainingFlowTest {

    private static final ZoneId ZONE = ZoneId.of("Africa/Luanda");
    private static final ZonedDateTime MORNING = ZonedDateTime.now(ZONE)
            .toLocalDate()
            .atTime(7, 30)
            .atZone(ZONE);

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void logsSessionIdempotentlyAndTotalsTheDay() throws Exception {
        String token = register("treino@mova.ao");
        UUID squat = insertExercise("Agachamento livre", "agachamento-livre", "LEGS");
        UUID clientId = UUID.randomUUID();
        String day = MORNING.toLocalDate().format(DateTimeFormatter.ISO_DATE);

        String body = """
                {
                  "clientId": "%s",
                  "startedAt": "%s",
                  "perceivedEffort": 7,
                  "notes": "Pernas",
                  "sets": [
                    {"exerciseId": "%s", "reps": 12, "weightKg": 60},
                    {"exerciseId": "%s", "reps": 10, "weightKg": 60}
                  ]
                }
                """.formatted(clientId, MORNING.toInstant(), squat, squat);

        mockMvc.perform(post("/api/v1/training/sessions")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.perceivedEffort").value(7))
                .andExpect(jsonPath("$.setCount").value(2))
                .andExpect(jsonPath("$.totalReps").value(22))
                // 12 * 60 kg + 10 * 60 kg
                .andExpect(jsonPath("$.volumeKg").value(1320.0))
                .andExpect(jsonPath("$.sets[0].setIndex").value(1))
                .andExpect(jsonPath("$.sets[1].setIndex").value(2));

        // Replaying the queued write must not count the workout twice.
        mockMvc.perform(post("/api/v1/training/sessions")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated());

        mockMvc.perform(get("/api/v1/training/sessions?date=" + day)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.date").value(day))
                .andExpect(jsonPath("$.sessions").value(1))
                .andExpect(jsonPath("$.sets").value(2))
                .andExpect(jsonPath("$.volumeKg").value(1320.0))
                .andExpect(jsonPath("$.items[0].notes").value("Pernas"));
    }

    @Test
    void rejectsASetThatReferencesAnExerciseOutsideTheCatalogue() throws Exception {
        String token = register("fantasma@mova.ao");
        String body = """
                {"clientId": "%s", "sets": [{"exerciseId": "%s", "reps": 10}]}
                """.formatted(UUID.randomUUID(), UUID.randomUUID());

        mockMvc.perform(post("/api/v1/training/sessions")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("exercise_not_found"));
    }

    @Test
    void rejectsIncoherentNumbersBeforeTouchingTheDatabase() throws Exception {
        // Unique per class: the H2 context is shared with the other flow tests.
        String token = register("numeros-treino@mova.ao");
        UUID plank = insertExercise("Prancha", "prancha", "CORE");

        String zeroReps = """
                {"clientId": "%s", "sets": [{"exerciseId": "%s", "reps": 0}]}
                """.formatted(UUID.randomUUID(), plank);

        mockMvc.perform(post("/api/v1/training/sessions")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(zeroReps))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation_failed"));

        String emptySets = """
                {"clientId": "%s", "sets": []}
                """.formatted(UUID.randomUUID());

        mockMvc.perform(post("/api/v1/training/sessions")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(emptySets))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation_failed"));
    }

    private String register(String email) throws Exception {
        String body = """
                {"email":"%s","password":"SenhaForte123","displayName":"Atleta"}
                """.formatted(email);

        String response = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();

        return objectMapper.readTree(response).path("tokens").path("accessToken").asText();
    }

    private UUID insertExercise(String name, String slug, String muscleGroup) {
        UUID id = UUID.randomUUID();
        jdbc.update("""
                        insert into exercises (id, name, name_normalized, slug, muscle_group, equipment,
                                               difficulty, is_unilateral)
                        values (?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                id, name, name.toLowerCase(), slug, muscleGroup, "NONE", "BEGINNER", false);
        return id;
    }
}
