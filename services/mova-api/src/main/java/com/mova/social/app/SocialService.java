package com.mova.social.app;

import com.mova.core.error.ApiException;
import com.mova.core.security.CurrentUser;
import com.mova.core.util.Text;
import com.mova.identity.domain.User;
import com.mova.identity.domain.UserRepository;
import com.mova.profile.domain.UserProfile;
import com.mova.profile.domain.UserProfileRepository;
import com.mova.social.api.dto.AthleteView;
import com.mova.social.api.dto.FeedItemView;
import com.mova.social.api.dto.FeedView;
import com.mova.social.api.dto.KudosView;
import com.mova.social.domain.SessionKudos;
import com.mova.social.domain.SessionKudosRepository;
import com.mova.social.domain.UserFollow;
import com.mova.social.domain.UserFollowRepository;
import com.mova.training.domain.Exercise;
import com.mova.training.domain.ExerciseRepository;
import com.mova.training.domain.WorkoutSession;
import com.mova.training.domain.WorkoutSessionRepository;
import com.mova.training.domain.WorkoutSet;
import java.time.Clock;
import java.time.Instant;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * The social graph and the feed derived from it.
 *
 * <p>Three privacy rules shape everything here. Following is one-way and silent (nobody needs to
 * approve). The feed only shows workouts of profiles that are not PRIVATE, so the default state of
 * a new account leaks nothing. And kudos follow the same visibility rule as the feed, so an opaque
 * session id cannot be used to reach a workout that was never shown.
 */
@Service
public class SocialService {

    static final int ATHLETE_PAGE = 20;
    private static final int FEED_MIN = 1;
    private static final int FEED_MAX = 50;

    private final UserFollowRepository follows;
    private final SessionKudosRepository kudos;
    private final UserRepository users;
    private final UserProfileRepository profiles;
    private final WorkoutSessionRepository sessions;
    private final ExerciseRepository exercises;
    private final Clock clock;

    /**
     * Pair inserts (follow edge, kudos) run in their own transaction: losing a duplicate-key race
     * must not mark the surrounding transaction rollback-only, because the read after it still has
     * to answer with the state the winner produced.
     */
    private final TransactionTemplate insertNew;

    public SocialService(UserFollowRepository follows,
                         SessionKudosRepository kudos,
                         UserRepository users,
                         UserProfileRepository profiles,
                         WorkoutSessionRepository sessions,
                         ExerciseRepository exercises,
                         Clock clock,
                         PlatformTransactionManager transactionManager) {
        this.follows = follows;
        this.kudos = kudos;
        this.users = users;
        this.profiles = profiles;
        this.sessions = sessions;
        this.exercises = exercises;
        this.clock = clock;
        this.insertNew = new TransactionTemplate(transactionManager);
        this.insertNew.setPropagationBehavior(TransactionDefinition.PROPAGATION_REQUIRES_NEW);
    }

    /** Following twice is the same edge: the phone may retry a queued tap. */
    @Transactional
    public AthleteView follow(UUID targetId) {
        UUID me = CurrentUser.id();
        if (me.equals(targetId)) {
            throw ApiException.badRequest("cannot_follow_self", "You cannot follow yourself");
        }

        User target = users.findById(targetId)
                .filter(User::isActive)
                .orElseThrow(() -> ApiException.notFound("athlete_not_found",
                        "Athlete not found: " + targetId));

        if (!follows.existsByFollowerIdAndFolloweeId(me, targetId)) {
            try {
                insertNew.executeWithoutResult(status ->
                        follows.save(new UserFollow(me, targetId, clock.instant())));
            } catch (DataIntegrityViolationException race) {
                // The same edge was written by a concurrent tap; the state is already what we want.
            }
        }
        return AthleteView.from(target.getId(), profiles.findById(targetId).orElse(null), true);
    }

    /** Unfollowing never fails: an absent edge and a deleted one mean the same thing. */
    @Transactional
    public void unfollow(UUID targetId) {
        follows.deleteByFollowerIdAndFolloweeId(CurrentUser.id(), targetId);
    }

    @Transactional(readOnly = true)
    public List<AthleteView> following() {
        UUID me = CurrentUser.id();
        List<UserFollow> edges = follows.findByFollowerId(me);
        Map<UUID, UserProfile> byId = profilesById(
                edges.stream().map(UserFollow::getFolloweeId).toList());

        return edges.stream()
                .map(edge -> AthleteView.from(
                        edge.getFolloweeId(), byId.get(edge.getFolloweeId()), true))
                .sorted((a, b) -> a.displayName().compareToIgnoreCase(b.displayName()))
                .toList();
    }

    /** Discovery: only athletes who chose to be discoverable, never the reader themselves. */
    @Transactional(readOnly = true)
    public List<AthleteView> discover(String query) {
        UUID me = CurrentUser.id();
        String term = Text.trimToNull(query) == null ? "" : Text.trimToNull(query);

        Set<UUID> followed = follows.findByFollowerId(me).stream()
                .map(UserFollow::getFolloweeId)
                .collect(Collectors.toCollection(HashSet::new));

        return profiles.discover(me, UserProfile.Visibility.PRIVATE, term,
                        PageRequest.of(0, ATHLETE_PAGE)).stream()
                .map(profile -> AthleteView.from(
                        profile.getUserId(), profile, followed.contains(profile.getUserId())))
                .toList();
    }

    /**
     * One page of the feed, newest first. The cursor is the {@code startedAt} of the last item, so
     * the phone can page back without the page numbers shifting under it.
     */
    @Transactional(readOnly = true)
    public FeedView feed(Instant before, int limit) {
        UUID me = CurrentUser.id();
        int pageSize = Math.min(Math.max(limit, FEED_MIN), FEED_MAX);
        Instant cursor = before == null ? clock.instant() : before;

        List<UUID> followees = follows.findByFollowerId(me).stream()
                .map(UserFollow::getFolloweeId)
                .toList();
        if (followees.isEmpty()) {
            return new FeedView(List.of(), null);
        }

        Map<UUID, UserProfile> authors = profilesById(followees);
        List<UUID> visible = followees.stream()
                .filter(id -> {
                    UserProfile profile = authors.get(id);
                    return profile != null && profile.getVisibility() != UserProfile.Visibility.PRIVATE;
                })
                .toList();
        if (visible.isEmpty()) {
            return new FeedView(List.of(), null);
        }

        List<WorkoutSession> found =
                sessions.findFeed(visible, cursor, PageRequest.of(0, pageSize + 1));
        boolean hasMore = found.size() > pageSize;
        List<WorkoutSession> page = hasMore ? found.subList(0, pageSize) : found;
        if (page.isEmpty()) {
            return new FeedView(List.of(), null);
        }

        List<UUID> sessionIds = page.stream().map(WorkoutSession::getId).toList();
        Map<UUID, Long> counts = kudosCounts(sessionIds);
        Set<UUID> mine = kudos.findByUserIdAndSessionIdIn(me, sessionIds).stream()
                .map(SessionKudos::getSessionId)
                .collect(Collectors.toCollection(HashSet::new));
        Map<UUID, List<String>> exerciseNames = exerciseNames(page);

        List<FeedItemView> items = page.stream()
                .map(session -> new FeedItemView(
                        session.getId(),
                        session.getUserId(),
                        nameOf(authors.get(session.getUserId())),
                        avatarOf(authors.get(session.getUserId())),
                        session.getStartedAt(),
                        session.getPerceivedEffort(),
                        session.getNotes(),
                        session.getSets().size(),
                        session.getSets().stream().mapToInt(WorkoutSet::getReps).sum(),
                        roundVolume(session),
                        exerciseNames.getOrDefault(session.getId(), List.of()),
                        counts.getOrDefault(session.getId(), 0L),
                        mine.contains(session.getId())))
                .toList();

        Instant nextBefore = hasMore ? page.get(page.size() - 1).getStartedAt() : null;
        return new FeedView(items, nextBefore);
    }

    @Transactional
    public KudosView addKudos(UUID sessionId) {
        UUID me = CurrentUser.id();
        requireVisibleSession(sessionId, me);

        if (!kudos.existsBySessionIdAndUserId(sessionId, me)) {
            try {
                insertNew.executeWithoutResult(status ->
                        kudos.save(new SessionKudos(sessionId, me, clock.instant())));
            } catch (DataIntegrityViolationException race) {
                // The concurrent tap won the primary key; the count below already includes it.
            }
        }
        return new KudosView(kudos.countBySessionId(sessionId), true);
    }

    @Transactional
    public KudosView removeKudos(UUID sessionId) {
        UUID me = CurrentUser.id();
        requireVisibleSession(sessionId, me);

        kudos.deleteBySessionIdAndUserId(sessionId, me);
        return new KudosView(kudos.countBySessionId(sessionId), false);
    }

    /**
     * The same visibility rule as the feed: a workout of a PRIVATE profile does not exist for
     * anyone else, and a FOLLOWERS workout only exists for people who follow its author.
     */
    private WorkoutSession requireVisibleSession(UUID sessionId, UUID me) {
        WorkoutSession session = sessions.findById(sessionId)
                .orElseThrow(() -> ApiException.notFound("session_not_found",
                        "Workout not found: " + sessionId));

        UserProfile author = profiles.findById(session.getUserId()).orElse(null);
        boolean shared = author != null
                && (author.getVisibility() == UserProfile.Visibility.PUBLIC
                || (author.getVisibility() == UserProfile.Visibility.FOLLOWERS
                && follows.existsByFollowerIdAndFolloweeId(me, session.getUserId())));
        if (!shared) {
            throw ApiException.notFound("session_not_found", "Workout not found: " + sessionId);
        }
        return session;
    }

    private Map<UUID, UserProfile> profilesById(List<UUID> ids) {
        return profiles.findAllById(ids).stream()
                .collect(Collectors.toMap(UserProfile::getUserId, Function.identity()));
    }

    private static String nameOf(UserProfile profile) {
        return profile == null ? "Atleta MOVA" : profile.getDisplayName();
    }

    private static String avatarOf(UserProfile profile) {
        return profile == null ? null : profile.getAvatarUrl();
    }

    private Map<UUID, Long> kudosCounts(List<UUID> sessionIds) {
        Map<UUID, Long> counts = new HashMap<>();
        for (Object[] row : kudos.countBySessionIds(sessionIds)) {
            counts.put((UUID) row[0], ((Number) row[1]).longValue());
        }
        return counts;
    }

    /** Names in first-seen order, deduplicated: the card lists what was trained, not every set. */
    private Map<UUID, List<String>> exerciseNames(List<WorkoutSession> page) {
        Set<UUID> ids = new HashSet<>();
        page.forEach(session -> session.getSets().forEach(set -> ids.add(set.getExerciseId())));
        Map<UUID, Exercise> catalogue = exercises.findAllById(ids).stream()
                .collect(Collectors.toMap(Exercise::getId, Function.identity()));

        return page.stream().collect(Collectors.toMap(
                WorkoutSession::getId,
                session -> session.getSets().stream()
                        .map(set -> catalogue.get(set.getExerciseId()))
                        .filter(Objects::nonNull)
                        .map(Exercise::getName)
                        .collect(Collectors.toCollection(LinkedHashSet::new))
                        .stream()
                        .toList()));
    }

    private static double roundVolume(WorkoutSession session) {
        double volume = session.getSets().stream()
                .mapToDouble(set -> set.getReps() * set.getWeightKg())
                .sum();
        return Math.round(volume * 10d) / 10d;
    }
}
