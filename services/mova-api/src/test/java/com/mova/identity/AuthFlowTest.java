package com.mova.identity;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

/**
 * End-to-end slice: register -> authenticated call -> refresh -> replay detection.
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class AuthFlowTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Test
    void registerLoginAndRefresh() throws Exception {
        String body = """
                {
                  "email": "nzinga@mova.ao",
                  "password": "SenhaForte123",
                  "displayName": "Nzinga",
                  "phone": "923456789"
                }
                """;

        String registerResponse = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.user.region").value("AO"))
                .andExpect(jsonPath("$.user.phone").value("+244923456789"))
                .andExpect(jsonPath("$.tokens.accessToken").isNotEmpty())
                .andReturn().getResponse().getContentAsString();

        JsonNode session = objectMapper.readTree(registerResponse);
        String accessToken = session.path("tokens").path("accessToken").asText();
        String refreshToken = session.path("tokens").path("refreshToken").asText();

        // The profile is created from the UserRegisteredEvent, in the same transaction.
        mockMvc.perform(get("/api/v1/me").header("Authorization", "Bearer " + accessToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.user.email").value("nzinga@mova.ao"))
                .andExpect(jsonPath("$.profile.displayName").value("Nzinga"));

        // Rotating the refresh token returns a new pair.
        String refreshResponse = mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refreshToken + "\"}"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();

        String rotatedRefresh = objectMapper.readTree(refreshResponse)
                .path("tokens").path("refreshToken").asText();
        assertThat(rotatedRefresh).isNotEqualTo(refreshToken);

        // Replaying the already-rotated token must fail and kill the session family.
        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refreshToken + "\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("refresh_token_reused"));

        // The family revocation must have been committed, not rolled back with the 401.
        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + rotatedRefresh + "\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("refresh_token_reused"));
    }

    @Test
    void reuseRevokesOnlyTheAffectedSessionFamily() throws Exception {
        String email = "familias@mova.ao";
        JsonNode first = register(email, "Familias");
        String refreshA = first.path("tokens").path("refreshToken").asText();

        // A second login (another device) starts an independent family.
        String loginResponse = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"" + email + "\",\"password\":\"SenhaForte123\"}"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        String refreshB = objectMapper.readTree(loginResponse)
                .path("tokens").path("refreshToken").asText();

        String rotatedA = rotate(refreshA);

        // Replaying the rotated token of family A kills A, but not the other device.
        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refreshA + "\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("refresh_token_reused"));

        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + rotatedA + "\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("refresh_token_reused"));

        rotate(refreshB);
    }

    @Test
    void concurrentRefreshesOfTheSameTokenIssueAtMostOneSession() throws Exception {
        String refresh = register("concorrente@mova.ao", "Concorrente")
                .path("tokens").path("refreshToken").asText();

        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch start = new CountDownLatch(1);
        try {
            List<Future<JsonNode>> futures = new ArrayList<>();
            for (int i = 0; i < 2; i++) {
                futures.add(pool.submit(() -> {
                    start.await(5, TimeUnit.SECONDS);
                    String response = mockMvc.perform(post("/api/v1/auth/refresh")
                                    .contentType(MediaType.APPLICATION_JSON)
                                    .content("{\"refreshToken\":\"" + refresh + "\"}"))
                            .andReturn().getResponse().getContentAsString();
                    return objectMapper.readTree(response);
                }));
            }
            start.countDown();

            int ok = 0;
            int reused = 0;
            String winnerRefresh = null;
            for (Future<JsonNode> future : futures) {
                JsonNode body = future.get(20, TimeUnit.SECONDS);
                if (body.hasNonNull("tokens")) {
                    ok++;
                    winnerRefresh = body.path("tokens").path("refreshToken").asText();
                } else if ("refresh_token_reused".equals(body.path("code").asText())) {
                    reused++;
                }
            }
            assertThat(ok).isEqualTo(1);
            assertThat(reused).isEqualTo(1);
            assertThat(winnerRefresh).isNotBlank();

            // The concurrent replay is treated as reuse, so the winning token is revoked too.
            mockMvc.perform(post("/api/v1/auth/refresh")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"refreshToken\":\"" + winnerRefresh + "\"}"))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.code").value("refresh_token_reused"));
        } finally {
            pool.shutdownNow();
        }
    }

    @Test
    void logoutRevokesOnlyThePresentedToken() throws Exception {
        String email = "saida@mova.ao";
        JsonNode first = register(email, "Saida");
        String refreshA = first.path("tokens").path("refreshToken").asText();

        String loginResponse = mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"" + email + "\",\"password\":\"SenhaForte123\"}"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        String refreshB = objectMapper.readTree(loginResponse)
                .path("tokens").path("refreshToken").asText();

        mockMvc.perform(post("/api/v1/auth/logout")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refreshB + "\"}"))
                .andExpect(status().isNoContent());

        mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refreshB + "\"}"))
                .andExpect(status().isUnauthorized());

        rotate(refreshA);
    }

    @Test
    void protectedEndpointRequiresAuthentication() throws Exception {
        mockMvc.perform(get("/api/v1/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"));
    }

    @Test
    void unknownPathIsNotFoundNotServerError() throws Exception {
        String body = """
                {"email":"rotas@mova.ao","password":"SenhaForte123","displayName":"Rui"}
                """;
        String response = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String token = objectMapper.readTree(response)
                .path("tokens").path("accessToken").asText();

        // An unmapped path is a client mistake: 404 with a JSON body, never a 500.
        mockMvc.perform(get("/api/v1/nao-existe").header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("not_found"));
    }

    private JsonNode register(String email, String displayName) throws Exception {
        String body = """
                {"email":"%s","password":"SenhaForte123","displayName":"%s"}
                """.formatted(email, displayName);
        String response = mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        return objectMapper.readTree(response);
    }

    private String rotate(String refreshToken) throws Exception {
        String response = mockMvc.perform(post("/api/v1/auth/refresh")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"refreshToken\":\"" + refreshToken + "\"}"))
                .andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        return objectMapper.readTree(response).path("tokens").path("refreshToken").asText();
    }

    @Test
    void duplicateEmailIsRejected() throws Exception {
        String body = """
                {"email":"duarte@mova.ao","password":"SenhaForte123","displayName":"Duarte"}
                """;
        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isCreated());

        mockMvc.perform(post("/api/v1/auth/register")
                        .contentType(MediaType.APPLICATION_JSON).content(body))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("email_taken"));
    }
}
