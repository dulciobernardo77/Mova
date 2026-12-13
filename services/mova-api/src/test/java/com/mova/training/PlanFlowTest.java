package com.mova.training;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.ObjectMapper;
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
 * Plan flow end to end: templates are listed, adopting copies one privately (twice is idempotent),
 * the active plan exposes the rotation day, logging a session advances it, and a stale plan day
 * never loses the workout. Runs on H2 with the template inserted here, because Flyway is off in
 * tests.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class PlanFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void listsTemplatesAndAdoptsThemPrivately() throws Exception {
        String token = register("planos@mova.ao");
        Template template = insertTemplate("Corpo inteiro de teste");

        mockMvc.perform(get("/api/v1/training/plans").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id == '%s')]".formatted(template.planId())).isNotEmpty());

        String adopted = mockMvc.perform(post("/api/v1/training/plans/" + template.planId() + "/adopt")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.template").value(false))
                .andExpect(jsonPath("$.days[0].title").value("Dia A"))
                // The name comes resolved from the library, not from an id the client would join.
                .andExpect(jsonPath("$.days[0].exercises[0].name").value("Agachamento de teste"))
                .andExpect(jsonPath("$.days[0].exercises[0].sets").value(3))
                .andExpect(jsonPath("$.days[1].exercises[0].repsMin").value(8))
                .andReturn().getResponse().getContentAsString();

        String privateId = objectMapper.readTree(adopted).path("id").asText();
        // A retried adopt returns the same private copy instead of a second plan.
        mockMvc.perform(post("/api/v1/training/plans/" + template.planId() + "/adopt")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value(privateId));
    }

    @Test
    void rotationAdvancesOneDayPerLoggedSession() throws Exception {
        String token = register("rotacao@mova.ao");
        Template template = insertTemplate("Rotação de teste");

        String adopted = mockMvc.perform(post("/api/v1/training/plans/" + template.planId() + "/adopt")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String firstDay = objectMapper.readTree(adopted).path("days").get(0).path("id").asText();

        mockMvc.perform(get("/api/v1/training/plans/active").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.plan.title").value("Rotação de teste"))
                .andExpect(jsonPath("$.nextDayIndex").value(0));

        String body = """
                {"clientId": "%s", "planDayId": "%s",
                 "sets": [{"exerciseId": "%s", "reps": 10, "weightKg": 40}]}
                """.formatted(UUID.randomUUID(), firstDay, template.exerciseId());

        mockMvc.perform(post("/api/v1/training/sessions")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.planDayId").value(firstDay));

        mockMvc.perform(get("/api/v1/training/plans/active").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.nextDayIndex").value(1));
    }

    @Test
    void aStalePlanDayDoesNotLoseTheWorkout() throws Exception {
        String token = register("planoreplay@mova.ao");
        Template template = insertTemplate("Plano substituído");

        mockMvc.perform(post("/api/v1/training/plans/" + template.planId() + "/adopt")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isCreated());

        // The phone queued this session against a plan day that no longer exists.
        String body = """
                {"clientId": "%s", "planDayId": "%s",
                 "sets": [{"exerciseId": "%s", "reps": 8, "weightKg": 0}]}
                """.formatted(UUID.randomUUID(), UUID.randomUUID(), template.exerciseId());

        mockMvc.perform(post("/api/v1/training/sessions")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.planDayId").doesNotExist())
                .andExpect(jsonPath("$.setCount").value(1));
    }

    @Test
    void activePlanIs404UntilSomethingIsAdopted() throws Exception {
        String token = register("sem-plano@mova.ao");

        mockMvc.perform(get("/api/v1/training/plans/active").header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("no_active_plan"));
    }

    private record Template(UUID planId, UUID exerciseId) {
    }

    /** Two-day template with one exercise each, built on rows inserted directly. */
    private Template insertTemplate(String title) {
        UUID planId = UUID.randomUUID();
        UUID dayA = UUID.randomUUID();
        UUID dayB = UUID.randomUUID();
        UUID exerciseId = insertExercise("Agachamento de teste", "agachamento-teste-" + planId);

        // Hibernate builds the test schema (Flyway is off), so the Flyway column defaults do not
        // exist: timestamps are written explicitly, as the entity constructor does in production.
        jdbc.update("""
                        insert into workout_plans (id, owner_id, title, goal, level, location,
                                                   days_per_week, source, is_template,
                                                   created_at, updated_at)
                        values (?, null, ?, 'GENERAL_FITNESS', 'BEGINNER', 'HOME', 2, 'TEMPLATE', true,
                                now(), now())
                        """,
                planId, title);

        jdbc.update("""
                        insert into workout_plan_days (id, plan_id, day_index, title, focus)
                        values (?, ?, 0, 'Dia A', 'LEGS'), (?, ?, 1, 'Dia B', 'CORE')
                        """,
                dayA, planId, dayB, planId);

        // Hibernate builds the test schema (Flyway is off), so the gen_random_uuid() defaults do
        // not exist: ids are generated here, as the entity constructors do in production.
        jdbc.update("""
                        insert into workout_plan_exercises (id, plan_day_id, exercise_id, position, sets,
                                                           reps_min, reps_max, rest_seconds)
                        values (?, ?, ?, 0, 3, 10, 12, 60), (?, ?, ?, 0, 3, 8, 10, 45)
                        """,
                UUID.randomUUID(), dayA, exerciseId,
                UUID.randomUUID(), dayB, exerciseId);

        return new Template(planId, exerciseId);
    }

    private UUID insertExercise(String name, String slug) {
        UUID id = UUID.randomUUID();
        jdbc.update("""
                        insert into exercises (id, name, name_normalized, slug, muscle_group, equipment,
                                               difficulty, is_unilateral)
                        values (?, ?, ?, ?, 'LEGS', 'NONE', 'BEGINNER', false)
                        """,
                id, name, name.toLowerCase(), slug);
        return id;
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
}
