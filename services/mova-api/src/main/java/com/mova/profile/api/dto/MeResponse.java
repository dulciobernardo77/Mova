package com.mova.profile.api.dto;

import com.mova.identity.app.UserDirectory;

public record MeResponse(UserDirectory.UserSummary user, ProfileView profile) {
}
