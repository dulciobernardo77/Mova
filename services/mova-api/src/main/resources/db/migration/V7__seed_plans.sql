-- Seed: MOVA starter plans. `owner_id` stays null (templates shared by everyone); adopting one
-- clones it per user, so editing a template later never rewrites somebody's history.
--
-- Two plans on purpose: body weight at home (the majority of the market) and a barbell plan for
-- those with gym access. Ids are literals so re-running the statements is a no-op.

insert into workout_plans (id, owner_id, title, goal, level, location, days_per_week, source, is_template)
values
    ('00000000-0000-4000-8000-0000000000a1', null, 'Corpo inteiro em casa', 'GENERAL_FITNESS',
     'BEGINNER', 'HOME', 3, 'TEMPLATE', true),
    ('00000000-0000-4000-8000-0000000000b1', null, 'Força na academia', 'STRENGTH',
     'INTERMEDIATE', 'GYM', 3, 'TEMPLATE', true)
on conflict (id) do nothing;

insert into workout_plan_days (id, plan_id, day_index, title, focus)
values
    ('00000000-0000-4000-8000-000000000a11', '00000000-0000-4000-8000-0000000000a1', 0,
     'Dia A - Empurrar e core', 'CHEST'),
    ('00000000-0000-4000-8000-000000000a12', '00000000-0000-4000-8000-0000000000a1', 1,
     'Dia B - Puxar e postura', 'BACK'),
    ('00000000-0000-4000-8000-000000000a13', '00000000-0000-4000-8000-0000000000a1', 2,
     'Dia C - Pernas e cardio', 'LEGS'),
    ('00000000-0000-4000-8000-000000000b11', '00000000-0000-4000-8000-0000000000b1', 0,
     'Dia A - Peito e ombros', 'CHEST'),
    ('00000000-0000-4000-8000-000000000b12', '00000000-0000-4000-8000-0000000000b1', 1,
     'Dia B - Costas e biceps', 'BACK'),
    ('00000000-0000-4000-8000-000000000b13', '00000000-0000-4000-8000-0000000000b1', 2,
     'Dia C - Pernas', 'LEGS')
on conflict (id) do nothing;

insert into workout_plan_exercises (plan_day_id, exercise_id, position, sets, reps_min, reps_max, rest_seconds, notes)
select d.id, e.id, v.position, v.sets, v.reps_min, v.reps_max, v.rest_seconds, v.notes
from (values
    ('00000000-0000-4000-8000-000000000a11'::uuid, 'flexao-de-bracos', 0, 3, 8, 12, 60,
     'Corpo em linha reta; joelhos no chão se precisares.'),
    ('00000000-0000-4000-8000-000000000a11'::uuid, 'triceps-banco', 1, 3, 10, 12, 45, null),
    ('00000000-0000-4000-8000-000000000a11'::uuid, 'elevacao-de-pernas', 2, 3, 10, 15, 45,
     'Sem arquear a lombar.'),
    ('00000000-0000-4000-8000-000000000a12'::uuid, 'remada-invertida', 0, 3, 8, 12, 60, null),
    ('00000000-0000-4000-8000-000000000a12'::uuid, 'remada-com-elastico', 1, 3, 10, 12, 60,
     'Junta as omoplatas em cada repetição.'),
    ('00000000-0000-4000-8000-000000000a12'::uuid, 'mountain-climber', 2, 3, 20, 30, 45, null),
    ('00000000-0000-4000-8000-000000000a13'::uuid, 'agachamento-livre', 0, 3, 10, 15, 60, null),
    ('00000000-0000-4000-8000-000000000a13'::uuid, 'afundo-alternado', 1, 3, 8, 10, 60,
     'Repetições por perna.'),
    ('00000000-0000-4000-8000-000000000a13'::uuid, 'elevacao-de-gemeos', 2, 3, 15, 20, 45, null),
    ('00000000-0000-4000-8000-000000000a13'::uuid, 'jumping-jack', 3, 2, 30, 30, 30,
     'Aquecimento e finalizador.'),
    ('00000000-0000-4000-8000-000000000b11'::uuid, 'supino-com-barra', 0, 4, 6, 8, 120,
     'Barra desce controlada até ao peito.'),
    ('00000000-0000-4000-8000-000000000b11'::uuid, 'desenvolvimento-com-halteres', 1, 3, 8, 10, 90, null),
    ('00000000-0000-4000-8000-000000000b11'::uuid, 'triceps-banco', 2, 3, 10, 12, 60, null),
    ('00000000-0000-4000-8000-000000000b12'::uuid, 'levantamento-terra', 0, 4, 4, 6, 150,
     'Costas neutras; a barra fica junto ao corpo.'),
    ('00000000-0000-4000-8000-000000000b12'::uuid, 'barra-fixa', 1, 3, 5, 8, 120, null),
    ('00000000-0000-4000-8000-000000000b12'::uuid, 'rosca-biceps-halteres', 2, 3, 10, 12, 60, null),
    ('00000000-0000-4000-8000-000000000b13'::uuid, 'agachamento-com-halteres', 0, 4, 8, 10, 120, null),
    ('00000000-0000-4000-8000-000000000b13'::uuid, 'agachamento-sumo', 1, 3, 12, 15, 90, null),
    ('00000000-0000-4000-8000-000000000b13'::uuid, 'elevacao-de-gemeos', 2, 4, 15, 20, 60, null)
) as v(plan_day_id, slug, position, sets, reps_min, reps_max, rest_seconds, notes)
join workout_plan_days d on d.id = v.plan_day_id
join exercises e on e.slug = v.slug
where not exists (
    select 1 from workout_plan_exercises x
    where x.plan_day_id = d.id and x.position = v.position
);
