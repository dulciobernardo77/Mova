package com.mova.privacy;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.ZoneId;
import java.time.ZonedDateTime;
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
 * Data-subject rights end to end: the export must contain what was written, and the erasure must
 * leave no row behind while the credentials stop working.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class PrivacyFlowTest {

    private static final String PASSWORD = "SenhaForte123";
    private static final ZoneId ZONE = ZoneId.of("Africa/Luanda");
    private static final ZonedDateTime NOON = ZonedDateTime.now(ZONE)
            .toLocalDate()
            .atTime(12, 0)
            .atZone(ZONE);

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void exportsEveryRecordOfTheCaller() throws Exception {
        JsonNode session = register("dados@mova.ao");
        String token = session.path("tokens").path("accessToken").asText();

        mockMvc.perform(put("/api/v1/me/profile")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"displayName\":\"Dona Ana\",\"heightCm\":168.5}"))
                .andExpect(status().isOk());

        mockMvc.perform(put("/api/v1/nutrition/targets")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"kcal\":1800,\"proteinG\":140,\"carbsG\":180,\"fatG\":60}"))
                .andExpect(status().isOk());

        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientId": "%s", "mealType": "LUNCH", "loggedAt": "%s",
                                 "items": [{"label": "Calulu", "grams": 300, "kcal": 420}]}
                                """.formatted(UUID.randomUUID(), NOON.toInstant())))
                .andExpect(status().isCreated());

        mockMvc.perform(post("/api/v1/nutrition/water")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientId": "%s", "amountMl": 250, "loggedAt": "%s"}
                                """.formatted(UUID.randomUUID(), NOON.toInstant())))
                .andExpect(status().isOk());

        mockMvc.perform(get("/api/v1/me/export")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(header().string("Content-Disposition", containsString("mova-export-")))
                .andExpect(header().string("Content-Disposition", containsString(".json")))
                .andExpect(jsonPath("$.account.email").value("dados@mova.ao"))
                .andExpect(jsonPath("$.account.locale").value("pt-AO"))
                .andExpect(jsonPath("$.profile.displayName").value("Dona Ana"))
                .andExpect(jsonPath("$.profile.heightCm").value(168.5))
                .andExpect(jsonPath("$.nutrition.targets.length()").value(1))
                .andExpect(jsonPath("$.nutrition.targets[0].kcal").value(1800))
                .andExpect(jsonPath("$.nutrition.meals.length()").value(1))
                .andExpect(jsonPath("$.nutrition.meals[0].mealType").value("LUNCH"))
                .andExpect(jsonPath("$.nutrition.meals[0].items[0].label").value("Calulu"))
                .andExpect(jsonPath("$.nutrition.water.length()").value(1))
                .andExpect(jsonPath("$.nutrition.water[0].amountMl").value(250))
                // A password hash is never part of an export.
                .andExpect(jsonPath("$.account.passwordHash").doesNotExist());
    }

    @Test
    void erasureRequiresThePasswordAndRemovesEveryRow() throws Exception {
        JsonNode session = register("eliminar@mova.ao");
        String token = session.path("tokens").path("accessToken").asText();
        String refresh = session.path("tokens").path("refreshToken").asText();
        String userId = session.path("user").path("id").asText();

        String meal = mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientId": "%s", "mealType": "DINNER",
                                 "items": [{"label": "Mufete", "grams": 400, "kcal": 700}]}
                                """.formatted(UUID.randomUUID())))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String mealId = objectMapper.readTree(meal).path("id").asText();

        mockMvc.perform(post("/api/v1/nutrition/water")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientId": "%s", "amountMl": 500}
                                """.formatted(UUID.randomUUID())))
                .andExpect(status().isOk());

        // An empty body is a validation problem, a wrong password is a credential problem.
        mockMvc.perform(delete("/api/v1/me")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"password\":\"\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation_failed"));

        mockMvc.perform(delete("/api/v1/me")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"password\":\"Errada1234\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("invalid_credentials"));

        mockMvc.perform(delete("/api/v1/me")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"password": "%s"}
                                """.formatted(PASSWORD)))
                .andExpect(status().isNoContent());

        // Nothing is left behind, in any table that pointed at the account.
        assertThat(count("select count(*) from users where id = ?", userId)).isZero();
        assertThat(count("select count(*) from user_profiles where user_id = ?", userId)).isZero();
        assertThat(count("select count(*) from meal_logs where user_id = ?", userId)).isZero();
        assertThat(count("select count(*) from meal_log_items where meal_log_id = ?", mealId)).isZero();
        assertThat(count("select count(*) from water_logs where user_id = ?", userId)).isZero();
        assertThat(count("select count(*) from nutrition_targets where user_id = ?", userId)).isZero();
        assertThat(count("select count(*) from refresh_tokens where user_id = ?", userId)).isZero();

        // The credentials are gone with it: neither an old session nor a fresh login resurrects it.
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"email": "eliminar@mova.ao", "password": "%s"}
                                """.formatted(PASSWORD)))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("invalid_credentials"));

        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"refreshToken": "%s"}
                                """.formatted(refresh)))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("invalid_refresh_token"));

        mockMvc.perform(get("/api/v1/me/export")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("user_not_found"));
    }

    @Test
    void erasureAndExportNeedAnAuthenticatedCaller() throws Exception {
        mockMvc.perform(get("/api/v1/me/export"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(delete("/api/v1/me")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"password\":\"SenhaForte123\"}"))
                .andExpect(status().isUnauthorized());
    }

    private int count(String sql, String id) {
        Integer value = jdbc.queryForObject(sql, Integer.class, UUID.fromString(id));
        return value == null ? 0 : value;
    }

    private JsonNode register(String email) throws Exception {
        String body = """
                {"email":"%s","password":"%s","displayName":"Dona Ana"}
                """.formatted(email, PASSWORD);

        String response = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();

        return objectMapper.readTree(response);
    }
}
