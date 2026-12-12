package com.mova.nutrition;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

/**
 * Diary end to end: log with a catalogue food, replay the same clientId, read the day, water,
 * targets, delete. Runs on H2 (Flyway is disabled for tests, so the catalogue row is inserted here).
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class DiaryFlowTest {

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
    void logsMealIdempotentlyAndAddsUpTheDay() throws Exception {
        String token = register("diario@mova.ao");
        UUID foodId = insertFood("Muamba de galinha", 178.0, 12.4, 6.1, 11.8);
        UUID clientId = UUID.randomUUID();
        String day = NOON.toLocalDate().format(DateTimeFormatter.ISO_DATE);

        String mealBody = """
                {
                  "clientId": "%s",
                  "mealType": "LUNCH",
                  "loggedAt": "%s",
                  "items": [
                    {"foodId": "%s", "grams": 350},
                    {"label": "Sumo de múcua", "grams": 250, "kcal": 120, "carbsG": 28}
                  ]
                }
                """.formatted(clientId, NOON.toInstant(), foodId);

        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(mealBody))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.mealType").value("LUNCH"))
                .andExpect(jsonPath("$.source").value("MANUAL"))
                .andExpect(jsonPath("$.items.length()").value(2))
                // The server computes the macros: 178 kcal/100 g * 350 g
                .andExpect(jsonPath("$.items[0].label").value("Muamba de galinha"))
                .andExpect(jsonPath("$.items[0].kcal").value(623.0))
                .andExpect(jsonPath("$.items[1].label").value("Sumo de múcua"))
                .andExpect(jsonPath("$.items[1].kcal").value(120.0));

        // Replaying the queued write must not double count.
        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(mealBody))
                .andExpect(status().isCreated());

        mockMvc.perform(get("/api/v1/nutrition/day?date=" + day)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.date").value(day))
                .andExpect(jsonPath("$.meals.length()").value(1))
                .andExpect(jsonPath("$.totals.kcal").value(743.0))
                .andExpect(jsonPath("$.totals.proteinG").value(43.4))
                .andExpect(jsonPath("$.target.strategy").value("DEFAULT"))
                .andExpect(jsonPath("$.waterMl").value(0));
    }

    @Test
    void waterIsIdempotentAndTargetsAreVersionedToday() throws Exception {
        String token = register("agua@mova.ao");
        String waterBody = """
                {"clientId": "%s", "amountMl": 500, "loggedAt": "%s"}
                """.formatted(UUID.randomUUID(), NOON.toInstant());

        mockMvc.perform(post("/api/v1/nutrition/water")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(waterBody))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.waterMl").value(500));

        // Same clientId: replaying returns the same total instead of adding 500 ml again.
        mockMvc.perform(post("/api/v1/nutrition/water")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(waterBody))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.waterMl").value(500));

        mockMvc.perform(get("/api/v1/nutrition/targets")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.strategy").value("DEFAULT"))
                .andExpect(jsonPath("$.kcal").value(2000));

        mockMvc.perform(put("/api/v1/nutrition/targets")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"kcal\":1800,\"proteinG\":140,\"carbsG\":180,\"fatG\":60}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.strategy").value("MANUAL"))
                .andExpect(jsonPath("$.kcal").value(1800));

        // Updating again the same day revises the same row instead of creating a second one.
        mockMvc.perform(put("/api/v1/nutrition/targets")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"kcal\":1900,\"proteinG\":150,\"carbsG\":190,\"fatG\":62}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.kcal").value(1900));

        mockMvc.perform(get("/api/v1/nutrition/targets")
                        .header("Authorization", "Bearer " + token))
                .andExpect(jsonPath("$.kcal").value(1900));
    }

    @Test
    void rejectsFreeTextItemsWithoutNumbersAndValidatesBounds() throws Exception {
        String token = register("validacao@mova.ao");
        String day = NOON.toLocalDate().format(DateTimeFormatter.ISO_DATE);

        String body = """
                {
                  "clientId": "%s",
                  "mealType": "SNACK",
                  "items": [{"label": "Bolo de fubá", "grams": 100}]
                }
                """.formatted(UUID.randomUUID());

        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("item_needs_kcal"));

        String badMealType = """
                {"clientId": "%s", "mealType": "BRUNCH", "items": [{"label": "Café", "grams": 200, "kcal": 5}]}
                """.formatted(UUID.randomUUID());

        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(badMealType))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("invalid_meal_type"));

        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"clientId\":\"%s\",\"mealType\":\"LUNCH\",\"items\":[{\"label\":\"X\",\"grams\":0,\"kcal\":10}]}"
                                .formatted(UUID.randomUUID())))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation_failed"));

        mockMvc.perform(get("/api/v1/nutrition/day?date=" + day))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void deletesAMealAndClearsTheDay() throws Exception {
        String token = register("apagar@mova.ao");
        UUID clientId = UUID.randomUUID();
        String day = NOON.toLocalDate().format(DateTimeFormatter.ISO_DATE);

        String body = """
                {"clientId": "%s", "mealType": "DINNER", "loggedAt": "%s",
                 "items": [{"label": "Calulu", "grams": 300, "kcal": 420}]}
                """.formatted(clientId, NOON.toInstant());

        String response = mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();

        JsonNode meal = objectMapper.readTree(response);
        String mealId = meal.path("id").asText();
        assertThat(mealId).isNotEmpty();

        mockMvc.perform(delete("/api/v1/nutrition/meals/" + mealId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isNoContent());

        mockMvc.perform(get("/api/v1/nutrition/day?date=" + day)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.meals.length()").value(0))
                .andExpect(jsonPath("$.totals.kcal").value(0.0));

        // Someone else's id is a 404, not a silent success.
        mockMvc.perform(delete("/api/v1/nutrition/meals/" + mealId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("meal_log_not_found"));
    }

    @Test
    void malformedBodiesAndBadParametersAreClientErrors() throws Exception {
        String token = register("erros@mova.ao");

        // An unparsable body must be a 400, not a 500 hidden behind "internal_error".
        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"clientId\": \"not-a-uuid\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("malformed_json"));

        mockMvc.perform(get("/api/v1/nutrition/day?date=ontem")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("invalid_parameter"));
    }

    @Test
    void waterReplayedAfterMidnightKeepsTheDayItWasLoggedOn() throws Exception {
        String token = register("meianoite@mova.ao");
        ZonedDateTime lateYesterday = ZonedDateTime.now(ZONE)
                .toLocalDate()
                .minusDays(1)
                .atTime(23, 40)
                .atZone(ZONE);
        String yesterday = lateYesterday.toLocalDate().format(DateTimeFormatter.ISO_DATE);
        String today = NOON.toLocalDate().format(DateTimeFormatter.ISO_DATE);
        UUID clientId = UUID.randomUUID();

        mockMvc.perform(post("/api/v1/nutrition/water")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientId": "%s", "amountMl": 500, "loggedAt": "%s"}
                                """.formatted(clientId, lateYesterday.toInstant())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.date").value(yesterday))
                .andExpect(jsonPath("$.waterMl").value(500));

        // The queued replay only reaches the server after midnight and carries no timestamp: the
        // answer must still be yesterday, and today must stay untouched.
        mockMvc.perform(post("/api/v1/nutrition/water")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientId": "%s", "amountMl": 500}
                                """.formatted(clientId)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.date").value(yesterday))
                .andExpect(jsonPath("$.waterMl").value(500));

        mockMvc.perform(get("/api/v1/nutrition/day?date=" + today)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.waterMl").value(0));
    }

    @Test
    void rejectsNegativeMacrosAndIncoherentKcalRanges() throws Exception {
        String token = register("numeros@mova.ao");

        assertRejected(token, """
                {"label": "Calulu", "grams": 300, "kcal": 420, "proteinG": -12}
                """, "validation_failed");

        assertRejected(token, """
                {"label": "Calulu", "grams": 300, "kcal": 420, "confidence": 1.4}
                """, "validation_failed");

        assertRejected(token, """
                {"label": "Calulu", "grams": 300, "kcal": 420, "kcalMin": 700, "kcalMax": 500}
                """, "invalid_kcal_range");

        assertRejected(token, """
                {"label": "Calulu", "grams": 300, "kcal": 900, "kcalMin": 600, "kcalMax": 800}
                """, "invalid_kcal_range");

        // A coherent estimate with its uncertainty range is still accepted.
        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientId": "%s", "mealType": "LUNCH",
                                 "items": [{"label": "Mufete", "grams": 400, "kcal": 700,
                                            "kcalMin": 620, "kcalMax": 780, "confidence": 0.6}]}
                                """.formatted(UUID.randomUUID())))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.items[0].kcalMin").value(620.0))
                .andExpect(jsonPath("$.items[0].kcalMax").value(780.0));
    }

    @Test
    void concurrentWritesWithTheSameClientIdDoNotFail() throws Exception {
        String token = register("corrida@mova.ao");
        UUID clientId = UUID.randomUUID();
        String day = NOON.toLocalDate().format(DateTimeFormatter.ISO_DATE);
        String body = """
                {"clientId": "%s", "mealType": "LUNCH", "loggedAt": "%s",
                 "items": [{"label": "Kizaca", "grams": 250, "kcal": 210}]}
                """.formatted(clientId, NOON.toInstant());

        // Two replays of the same queued write arriving together: one inserts, the other must
        // answer with that record instead of surfacing the unique violation as a 500.
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            List<Future<Integer>> results = IntStream.range(0, 2)
                    .mapToObj(i -> pool.submit(() -> {
                        start.await();
                        return mockMvc.perform(post("/api/v1/nutrition/meals")
                                        .header("Authorization", "Bearer " + token)
                                        .contentType(MediaType.APPLICATION_JSON)
                                        .content(body))
                                .andReturn().getResponse().getStatus();
                    }))
                    .toList();
            start.countDown();

            for (Future<Integer> result : results) {
                assertThat(result.get(30, TimeUnit.SECONDS)).isEqualTo(201);
            }
        } finally {
            pool.shutdownNow();
        }

        mockMvc.perform(get("/api/v1/nutrition/day?date=" + day)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.meals.length()").value(1))
                .andExpect(jsonPath("$.totals.kcal").value(210.0));
    }

    private void assertRejected(String token, String item, String code) throws Exception {
        mockMvc.perform(post("/api/v1/nutrition/meals")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"clientId": "%s", "mealType": "LUNCH", "items": [%s]}
                                """.formatted(UUID.randomUUID(), item.strip())))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value(code));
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

    private UUID insertFood(String name, double kcal, double protein, double carbs, double fat) {
        UUID id = UUID.randomUUID();
        jdbc.update("""
                        insert into food_items (id, name, name_normalized, category, locale, region, kcal_100g,
                                                protein_g_100g, carbs_g_100g, fat_g_100g, source, verified, confidence)
                        values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                        """,
                id, name, name.toLowerCase(), "MAIN_DISH", "pt-AO", "AO", kcal, protein, carbs, fat,
                "CURATED", false, 0.7);
        return id;
    }
}
