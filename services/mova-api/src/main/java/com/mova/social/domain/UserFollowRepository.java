package com.mova.social.domain;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface UserFollowRepository extends JpaRepository<UserFollow, FollowId> {

    boolean existsByFollowerIdAndFolloweeId(UUID followerId, UUID followeeId);

    /** Derived delete: unfollowing an edge that never existed is a no-op, not an error. */
    long deleteByFollowerIdAndFolloweeId(UUID followerId, UUID followeeId);

    List<UserFollow> findByFollowerId(UUID followerId);

    List<UserFollow> findByFolloweeId(UUID followeeId);
}
