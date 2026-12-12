-- MOVA: training library (exercises, plans, performed sessions).

create table exercises (
    id             uuid         primary key default gen_random_uuid(),
    name           varchar(120) not null,
    slug           varchar(140) not null,
    muscle_group   varchar(30)  not null,
    equipment      varchar(30)  not null default 'NONE',
    difficulty     varchar(20)  not null default 'BEGINNER',
    is_unilateral  boolean      not null default false,
    instructions   text,
    demo_video_url text,
    created_at     timestamptz  not null default now()
);

comment on column exercises.equipment is 'NONE | DUMBBELL | BARBELL | BAND | KETTLEBELL | MACHINE | PULLUP_BAR';
comment on column exercises.muscle_group is 'CHEST | BACK | LEGS | SHOULDERS | ARMS | CORE | FULL_BODY | CARDIO';

create unique index ux_exercises_slug on exercises (slug);
create index ix_exercises_muscle_equipment on exercises (muscle_group, equipment);

create table workout_plans (
    id          uuid         primary key,
    owner_id    uuid         references users (id) on delete cascade,
    title       varchar(120) not null,
    goal        varchar(30)  not null,
    level       varchar(20)  not null,
    location    varchar(20)  not null default 'HOME',
    days_per_week integer    not null default 3,
    source      varchar(20)  not null default 'TEMPLATE',
    is_template boolean      not null default false,
    created_at  timestamptz  not null default now(),
    updated_at  timestamptz  not null default now()
);

comment on column workout_plans.owner_id is 'NULL for MOVA templates shared by everyone.';
comment on column workout_plans.source is 'TEMPLATE | AI | USER';

create index ix_workout_plans_owner on workout_plans (owner_id);
create index ix_workout_plans_templates on workout_plans (is_template, goal, level);

create table workout_plan_days (
    id         uuid        primary key default gen_random_uuid(),
    plan_id    uuid        not null references workout_plans (id) on delete cascade,
    day_index  integer     not null,
    title      varchar(80) not null,
    focus      varchar(40)
);

create unique index ux_plan_days_order on workout_plan_days (plan_id, day_index);

create table workout_plan_exercises (
    id           uuid    primary key default gen_random_uuid(),
    plan_day_id  uuid    not null references workout_plan_days (id) on delete cascade,
    exercise_id  uuid    not null references exercises (id),
    position     integer not null,
    sets         integer not null default 3,
    reps_min     integer not null default 8,
    reps_max     integer not null default 12,
    rest_seconds integer not null default 60,
    notes        varchar(200)
);

create index ix_plan_exercises_day on workout_plan_exercises (plan_day_id, position);

create table workout_sessions (
    id               uuid        primary key,
    user_id          uuid        not null references users (id) on delete cascade,
    plan_day_id      uuid        references workout_plan_days (id) on delete set null,
    started_at       timestamptz not null,
    finished_at      timestamptz,
    perceived_effort integer,
    notes            varchar(400),
    client_id        uuid        not null,
    created_at       timestamptz not null default now()
);

comment on table workout_sessions is 'A workout being (or already) performed. client_id makes offline sync idempotent.';

create unique index ux_workout_sessions_client on workout_sessions (user_id, client_id);
create index ix_workout_sessions_user_started on workout_sessions (user_id, started_at desc);

create table workout_sets (
    id          uuid             primary key default gen_random_uuid(),
    session_id  uuid             not null references workout_sessions (id) on delete cascade,
    exercise_id uuid             not null references exercises (id),
    set_index   integer          not null,
    reps        integer          not null,
    weight_kg   double precision not null default 0,
    rpe         double precision,
    completed_at timestamptz    not null default now()
);

create index ix_workout_sets_session on workout_sets (session_id, exercise_id, set_index);
