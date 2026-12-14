-- MOVA social: the follow graph and kudos on workouts.
-- The feed is derived from these two tables plus the workout log; nothing is denormalised,
-- so an unfollow or a profile going private takes effect on the next read.

create table user_follows (
    follower_id uuid        not null references users (id) on delete cascade,
    followee_id uuid        not null references users (id) on delete cascade,
    created_at  timestamptz not null default now(),
    primary key (follower_id, followee_id),
    constraint ck_user_follows_not_self check (follower_id <> followee_id)
);

comment on table user_follows is 'Directed follow graph. Following is one-way and needs no approval.';

create index ix_user_follows_followee on user_follows (followee_id);

create table session_kudos (
    session_id uuid        not null references workout_sessions (id) on delete cascade,
    user_id    uuid        not null references users (id) on delete cascade,
    created_at timestamptz not null default now(),
    primary key (session_id, user_id)
);

comment on table session_kudos is 'One congratulation per user per workout; the count is derived on read.';

create index ix_session_kudos_user on session_kudos (user_id, created_at desc);
