package com.mova.core.security;

import java.util.ArrayList;
import java.util.Collection;
import java.util.List;
import org.springframework.core.convert.converter.Converter;
import org.springframework.security.authentication.AbstractAuthenticationToken;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationToken;

/**
 * Turns JWT claims into Spring Security authorities.
 *
 * <ul>
 *   <li>{@code scope} claim: {@code "user premium"} becomes {@code SCOPE_user}, {@code SCOPE_premium}
 *       (use with {@code @PreAuthorize("hasAuthority('SCOPE_premium')")}).</li>
 *   <li>{@code rgn} claim (ISO region) becomes {@code REGION_AO}, useful for content gating.</li>
 * </ul>
 */
public class ScopeAwareJwtConverter implements Converter<Jwt, AbstractAuthenticationToken> {

    @Override
    public AbstractAuthenticationToken convert(Jwt jwt) {
        List<GrantedAuthority> authorities = new ArrayList<>();

        String scope = jwt.getClaimAsString("scope");
        if (scope != null) {
            for (String value : scope.split(" ")) {
                if (!value.isBlank()) {
                    authorities.add(new SimpleGrantedAuthority("SCOPE_" + value.trim()));
                }
            }
        }

        String region = jwt.getClaimAsString("rgn");
        if (region != null && !region.isBlank()) {
            authorities.add(new SimpleGrantedAuthority("REGION_" + region.trim().toUpperCase()));
        }

        return new JwtAuthenticationToken(jwt, authorities, jwt.getSubject());
    }

    /**
     * Convenience for tests and for callers that only need the authority collection.
     */
    static Collection<GrantedAuthority> authoritiesOf(String... scopes) {
        List<GrantedAuthority> authorities = new ArrayList<>();
        for (String scope : scopes) {
            authorities.add(new SimpleGrantedAuthority("SCOPE_" + scope));
        }
        return authorities;
    }
}
