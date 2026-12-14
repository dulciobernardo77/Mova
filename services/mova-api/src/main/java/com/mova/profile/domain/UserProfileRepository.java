package com.mova.profile.domain;

import java.util.List;
import java.util.UUID;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface UserProfileRepository extends JpaRepository<UserProfile, UUID> {

    /**
     * People the reader can discover: everyone whose visibility is not PRIVATE, never themselves.
     * An empty query lists athletes alphabetically, which doubles as the follow suggestions.
     */
    @Query("""
            select p from UserProfile p
            where p.visibility <> :hidden
              and p.userId <> :me
              and (:query = '' or lower(p.displayName) like lower(concat('%', :query, '%')))
            order by p.displayName asc
            """)
    List<UserProfile> discover(@Param("me") UUID me,
                               @Param("hidden") UserProfile.Visibility hidden,
                               @Param("query") String query,
                               Pageable pageable);
}
