-- MOVA: nutrition catalogue. The differentiator lives here: African dishes with household
-- portions, so a user can log "1 concha de funge" instead of guessing grams.

create table food_items (
    id              uuid             primary key default gen_random_uuid(),
    name            varchar(120)     not null,
    name_normalized varchar(120)     not null,
    category        varchar(40)      not null,
    locale          varchar(10)      not null default 'pt-AO',
    region          varchar(10)      not null default 'AO',
    kcal_100g       double precision not null,
    protein_g_100g  double precision not null default 0,
    carbs_g_100g    double precision not null default 0,
    fat_g_100g      double precision not null default 0,
    fiber_g_100g    double precision,
    source          varchar(20)      not null default 'CURATED',
    verified        boolean          not null default false,
    confidence      double precision not null default 0.7,
    created_at      timestamptz      not null default now(),
    updated_at      timestamptz      not null default now()
);

comment on table food_items is 'Reference foods with composition per 100 g.';
comment on column food_items.source is 'CURATED | USER | AI_DERIVED | IMPORTED';
comment on column food_items.confidence is '0..1 confidence in the composition data.';

create unique index ux_food_items_name_region on food_items (name_normalized, region);
create index ix_food_items_category on food_items (category);
-- Search uses `name_normalized like '%term%'`, which is enough for a curated catalogue and needs
-- no extensions. Swap in a pg_trgm GIN index once the table grows (post-MVP, opt-in).

create table food_servings (
    id         uuid             primary key default gen_random_uuid(),
    food_id    uuid             not null references food_items (id) on delete cascade,
    label      varchar(60)      not null,
    grams      double precision not null,
    is_default boolean          not null default false
);

comment on table food_servings is 'Household portions: "1 concha", "1 prato raso", "1 unidade média".';

create index ix_food_servings_food on food_servings (food_id);

create table food_synonyms (
    id      uuid        primary key default gen_random_uuid(),
    food_id uuid        not null references food_items (id) on delete cascade,
    term    varchar(120) not null,
    locale  varchar(10) not null default 'pt-AO'
);

comment on table food_synonyms is 'Regional/alternative names used by the AI resolver and by search.';

create unique index ux_food_synonyms_term on food_synonyms (food_id, term);
create index ix_food_synonyms_term on food_synonyms (term);

-- Daily intake is the write-heavy table of this module; partition by month when it grows.
create table meal_logs (
    id             uuid        primary key,
    user_id        uuid        not null references users (id) on delete cascade,
    logged_at      timestamptz not null,
    meal_type      varchar(20) not null,
    source         varchar(20) not null default 'MANUAL',
    photo_media_id uuid,
    client_id      uuid        not null,
    created_at     timestamptz not null default now()
);

create unique index ux_meal_logs_client on meal_logs (user_id, client_id);
create index ix_meal_logs_user_logged on meal_logs (user_id, logged_at desc);

create table meal_log_items (
    id             uuid             primary key default gen_random_uuid(),
    meal_log_id    uuid             not null references meal_logs (id) on delete cascade,
    food_id        uuid             references food_items (id),
    raw_label      varchar(160),
    grams          double precision not null,
    kcal           double precision not null,
    kcal_min       double precision,
    kcal_max       double precision,
    protein_g      double precision not null default 0,
    carbs_g        double precision not null default 0,
    fat_g          double precision not null default 0,
    confidence     double precision,
    user_corrected boolean          not null default false,
    created_at     timestamptz      not null default now()
);

comment on table meal_log_items is 'One logged item. kcal_min/max carry AI uncertainty ranges.';

create index ix_meal_log_items_log on meal_log_items (meal_log_id);
create index ix_meal_log_items_food on meal_log_items (food_id);

create table water_logs (
    id      uuid             primary key default gen_random_uuid(),
    user_id uuid             not null references users (id) on delete cascade,
    amount_ml integer        not null,
    logged_at timestamptz    not null,
    client_id uuid           not null
);

create unique index ux_water_logs_client on water_logs (user_id, client_id);
create index ix_water_logs_user_logged on water_logs (user_id, logged_at desc);

create table nutrition_targets (
    id             uuid             primary key default gen_random_uuid(),
    user_id        uuid             not null references users (id) on delete cascade,
    strategy       varchar(30)      not null,
    kcal           integer          not null,
    protein_g      integer          not null,
    carbs_g        integer          not null,
    fat_g          integer          not null,
    effective_from date             not null,
    created_at     timestamptz      not null default now()
);

create unique index ux_nutrition_targets_user_from on nutrition_targets (user_id, effective_from);
