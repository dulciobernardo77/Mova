package com.mova.profile.api;

import com.mova.core.security.CurrentUser;
import com.mova.identity.app.UserDirectory;
import com.mova.profile.api.dto.MeResponse;
import com.mova.profile.api.dto.ProfileView;
import com.mova.profile.api.dto.UpdateProfileRequest;
import com.mova.profile.app.ProfileService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/me")
@Tag(name = "Profile", description = "The authenticated user's account and profile")
public class MeController {

    private final ProfileService profileService;
    private final UserDirectory userDirectory;

    public MeController(ProfileService profileService, UserDirectory userDirectory) {
        this.profileService = profileService;
        this.userDirectory = userDirectory;
    }

    @GetMapping
    @Operation(summary = "Get the current account and profile")
    public MeResponse me() {
        UUID userId = CurrentUser.id();
        return new MeResponse(userDirectory.require(userId), profileService.get(userId));
    }

    @PutMapping("/profile")
    @Operation(summary = "Update the current profile (partial update)")
    public ProfileView updateProfile(@Valid @RequestBody UpdateProfileRequest request) {
        return profileService.update(CurrentUser.id(), request);
    }
}
