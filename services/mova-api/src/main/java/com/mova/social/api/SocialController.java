package com.mova.social.api;

import com.mova.social.api.dto.AthleteView;
import com.mova.social.api.dto.FeedView;
import com.mova.social.api.dto.KudosView;
import com.mova.social.app.SocialService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/social")
@Tag(name = "Social", description = "Follow graph, workout feed and kudos")
public class SocialController {

    private final SocialService social;

    public SocialController(SocialService social) {
        this.social = social;
    }

    @GetMapping("/feed")
    @Operation(summary = "Workouts of the athletes you follow, newest first")
    public FeedView feed(
            @RequestParam(required = false) Instant before,
            @RequestParam(defaultValue = "20") int limit) {
        return social.feed(before, limit);
    }

    @GetMapping("/athletes")
    @Operation(summary = "Discover athletes who are not private")
    public List<AthleteView> athletes(@RequestParam(required = false) String query) {
        return social.discover(query);
    }

    @GetMapping("/following")
    @Operation(summary = "The athletes the current user follows")
    public List<AthleteView> following() {
        return social.following();
    }

    @PostMapping("/following/{userId}")
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Follow an athlete (idempotent)")
    public AthleteView follow(@PathVariable UUID userId) {
        return social.follow(userId);
    }

    @DeleteMapping("/following/{userId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Unfollow an athlete (idempotent)")
    public void unfollow(@PathVariable UUID userId) {
        social.unfollow(userId);
    }

    @PostMapping("/sessions/{sessionId}/kudos")
    @Operation(summary = "Congratulate a workout (idempotent)")
    public KudosView addKudos(@PathVariable UUID sessionId) {
        return social.addKudos(sessionId);
    }

    @DeleteMapping("/sessions/{sessionId}/kudos")
    @Operation(summary = "Take back a congratulation (idempotent)")
    public KudosView removeKudos(@PathVariable UUID sessionId) {
        return social.removeKudos(sessionId);
    }
}
