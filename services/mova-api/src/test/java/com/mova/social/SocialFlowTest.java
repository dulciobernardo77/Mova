package com.mova.social;

import static org.hamcrest.Matchers.hasSize;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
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
 * Social flow end to end: following brings workouts into the feed, kudos are idempotent, and a
 * PRIVATE profile never leaks a workout even to somebody who follows it. Runs on H2 (Flyway is off,
 * so the exercise row is inserted here).
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class SocialFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JdbcTemplate jdbc;

    @Test
    void followsAnAthleteAndSeesTheWorkoutInTheFeed() throws Exception {
        Athlete alice = register("social-alice@mova.ao", "Atleta Alice");
        Athlete bob = register("social-bob@mova.ao", "Atleta Bob");
        makePublic(bob.token());
        UUID squat = insertExercise("Agachamento social", "agachamento-social");
        String sessionId = logSession(bob.token(), squat);

        // The author is public, but following is what brings the workout into the feed.
        assertFeedEmpty(alice.token());
        follow(alice.token(), bob.id());

        mockMvc.perform(get("/api/v1/social/feed").header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items", hasSize(1)))
                .andExpect(jsonPath("$.items[0].id").value(sessionId))
                .andExpect(jsonPath("$.items[0].authorName").value("Atleta Bob"))
                .andExpect(jsonPath("$.items[0].setCount").value(3))
                .andExpect(jsonPath("$.items[0].totalReps").value(30))
                // 3 sets x 10 reps x 60 kg
                .andExpect(jsonPath("$.items[0].volumeKg").value(1800.0))
                // Names come resolved, so the card never joins ids to a catalogue page.
                .andExpect(jsonPath("$.items[0].exercises[0]").value("Agachamento social"))
                .andExpect(jsonPath("$.items[0].kudos").value(0))
                .andExpect(jsonPath("$.items[0].kudosByMe").value(false))
                // One page holds everything, so there is no cursor to follow.
                .andExpect(jsonPath("$.nextBefore").doesNotExist());

        // Two taps are one congratulation, and taking it back leaves zero.
        for (int tap = 0; tap < 2; tap++) {
            mockMvc.perform(post("/api/v1/social/sessions/" + sessionId + "/kudos")
                            .header("Authorization", "Bearer " + alice.token()))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.kudos").value(1))
                    .andExpect(jsonPath("$.kudosByMe").value(true));
        }

        mockMvc.perform(delete("/api/v1/social/sessions/" + sessionId + "/kudos")
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.kudos").value(0))
                .andExpect(jsonPath("$.kudosByMe").value(false));

        // Unfollowing hides the workout again; the workout itself is untouched.
        mockMvc.perform(delete("/api/v1/social/following/" + bob.id())
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isNoContent());
        assertFeedEmpty(alice.token());
    }

    @Test
    void aPrivateAthleteNeverLeaksIntoTheFeedOrKudos() throws Exception {
        Athlete alice = register("social-privado-alice@mova.ao", "Atleta Alice");
        Athlete carol = register("social-privado-carol@mova.ao", "Atleta Carol");
        UUID squat = insertExercise("Agachamento escondido", "agachamento-escondido");
        // Carol never changed her visibility, so she is PRIVATE by default.
        String sessionId = logSession(carol.token(), squat);

        follow(alice.token(), carol.id());
        assertFeedEmpty(alice.token());

        // An opaque session id cannot reach a workout that was never shown.
        mockMvc.perform(post("/api/v1/social/sessions/" + sessionId + "/kudos")
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("session_not_found"));
    }

    @Test
    void followingIsIdempotentAndSelfFollowIsRejected() throws Exception {
        Athlete alice = register("social-repetida-alice@mova.ao", "Atleta Alice");
        Athlete bob = register("social-repetida-bob@mova.ao", "Atleta Bob");

        follow(alice.token(), bob.id());
        // A retried tap is the same edge, not a conflict.
        follow(alice.token(), bob.id());

        mockMvc.perform(get("/api/v1/social/following")
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].id").value(bob.id().toString()))
                .andExpect(jsonPath("$[0].following").value(true));

        mockMvc.perform(post("/api/v1/social/following/" + alice.id())
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("cannot_follow_self"));

        mockMvc.perform(post("/api/v1/social/following/" + UUID.randomUUID())
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("athlete_not_found"));
    }

    @Test
    void discoveryOnlyShowsNonPrivateAthletes() throws Exception {
        Athlete alice = register("social-descoberta-alice@mova.ao", "Descoberta Alice");
        Athlete bob = register("social-descoberta-bob@mova.ao", "Descoberta Bob");
        makePublic(bob.token());

        // Other test classes share this H2 context, so the query matches this pair only.
        // .param() encodes the space; a literal %20 in the URL reaches the controller undecoded.
        mockMvc.perform(get("/api/v1/social/athletes").param("query", "descoberta bob")
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].displayName").value("Descoberta Bob"));

        // The default PRIVATE visibility keeps an athlete out of discovery...
        mockMvc.perform(get("/api/v1/social/athletes").param("query", "descoberta alice")
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(0)));

        // ...until they choose to be found.
        makePublic(alice.token());
        mockMvc.perform(get("/api/v1/social/athletes").param("query", "descoberta alice")
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isOk())
                // Never yourself, even when public.
                .andExpect(jsonPath("$", hasSize(0)));
    }

    @Test
    void kudosReachAPublicAthleteWithoutFollowingButStayOutOfTheFeed() throws Exception {
        Athlete alice = register("social-publica-alice@mova.ao", "Atleta Alice");
        Athlete dave = register("social-publica-dave@mova.ao", "Atleta Dave");
        makePublic(dave.token());
        UUID squat = insertExercise("Agachamento publico", "agachamento-publico");
        String sessionId = logSession(dave.token(), squat);

        // The feed is the follow graph; kudos only need the workout to be visible.
        assertFeedEmpty(alice.token());
        mockMvc.perform(post("/api/v1/social/sessions/" + sessionId + "/kudos")
                        .header("Authorization", "Bearer " + alice.token()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.kudos").value(1));
    }

    private record Athlete(UUID id, String token) {
    }

    private Athlete register(String email, String displayName) throws Exception {
        String body = """
                {"email":"%s","password":"SenhaForte123","displayName":"%s"}
                """.formatted(email, displayName);

        String response = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();

        var json = objectMapper.readTree(response);
        return new Athlete(
                UUID.fromString(json.path("user").path("id").asText()),
                json.path("tokens").path("accessToken").asText());
    }

    private void makePublic(String token) throws Exception {
        mockMvc.perform(put("/api/v1/me/profile")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"visibility\":\"PUBLIC\"}"))
                .andExpect(status().isOk());
    }

    private void follow(String token, UUID athleteId) throws Exception {
        mockMvc.perform(post("/api/v1/social/following/" + athleteId)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.following").value(true));
    }

    private void assertFeedEmpty(String token) throws Exception {
        mockMvc.perform(get("/api/v1/social/feed").header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.items", hasSize(0)));
    }

    private String logSession(String token, UUID exerciseId) throws Exception {
        String body = """
                {"clientId": "%s",
                 "sets": [{"exerciseId": "%s", "reps": 10, "weightKg": 60},
                          {"exerciseId": "%s", "reps": 10, "weightKg": 60},
                          {"exerciseId": "%s", "reps": 10, "weightKg": 60}]}
                """.formatted(UUID.randomUUID(), exerciseId, exerciseId, exerciseId);

        String response = mockMvc.perform(post("/api/v1/training/sessions")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();

        return objectMapper.readTree(response).path("id").asText();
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
}
