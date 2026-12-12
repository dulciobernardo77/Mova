package com.mova.identity;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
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
