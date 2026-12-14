package com.mova.social.api.dto;

import com.mova.profile.domain.UserProfile;
import java.util.UUID;

/** Someone the user can follow, with the fields the feed card and the picker need. */
public record AthleteView(UUID id, String displayName, String visibility, boolean following) {

    public static AthleteView from(UUID id, UserProfile profile, boolean following) {
        return new AthleteView(
                id,
                profile == null ? "Atleta MOVA" : profile.getDisplayName(),
                profile == null ? UserProfile.Visibility.PRIVATE.name() : profile.getVisibility().name(),
                following);
    }
}
