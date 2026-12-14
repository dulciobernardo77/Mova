package com.mova.social.api.dto;

/** The count after a kudos toggle, so the button updates without refetching the feed. */
public record KudosView(long kudos, boolean kudosByMe) {
}
