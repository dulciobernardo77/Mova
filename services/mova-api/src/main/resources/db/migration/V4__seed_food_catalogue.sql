-- Seed: Angolan / Central-African food catalogue (first slice of the MOVA differentiator).
--
-- IMPORTANT: composition values are curated approximations compiled from regional food
-- composition tables and typical home recipes. They are flagged verified = false until a
-- nutritionist signs each row off, and confidence reflects how much the dish varies by recipe
-- (a calulu with more palm oil is meaningfully different from a lean one).
--
-- Household portions matter more than per-100g precision here: users log "1 concha",
-- not "180 g".

insert into food_items (name, name_normalized, category, locale, region, kcal_100g,
                        protein_g_100g, carbs_g_100g, fat_g_100g, fiber_g_100g,
                        source, verified, confidence)
values
    ('Funge de bombó',               'funge de bombo',              'PREPARED',  'pt-AO', 'AO', 125, 0.9, 29.5,  0.2, 1.5, 'CURATED', false, 0.65),
    ('Funge de milho',               'funge de milho',              'PREPARED',  'pt-AO', 'AO', 112, 2.3, 23.5,  0.7, 1.8, 'CURATED', false, 0.65),
    ('Bombó cozido (mandioca)',      'bombo cozido (mandioca)',     'TUBER',     'pt-AO', 'AO', 160, 1.4, 38.0,  0.3, 1.8, 'CURATED', false, 0.80),
    ('Mandioca frita',               'mandioca frita',              'TUBER',     'pt-AO', 'AO', 312, 1.3, 40.0, 15.0, 2.0, 'CURATED', false, 0.70),
    ('Kizaca (folhas de mandioca)',  'kizaca (folhas de mandioca)', 'VEGETABLE', 'pt-AO', 'AO', 118, 2.6, 12.0,  6.5, 5.0, 'CURATED', false, 0.60),
    ('Calulu de peixe',              'calulu de peixe',             'PREPARED',  'pt-AO', 'AO', 132, 12.5, 4.5,  7.2, 1.6, 'CURATED', false, 0.55),
    ('Muamba de galinha',            'muamba de galinha',           'PREPARED',  'pt-AO', 'AO', 178, 13.0, 5.0, 12.0, 1.8, 'CURATED', false, 0.55),
    ('Feijão de óleo de palma',      'feijao de oleo de palma',     'LEGUME',    'pt-AO', 'AO', 152,  7.0, 13.5,  8.2, 5.5, 'CURATED', false, 0.60),
    ('Arroz de coco',                'arroz de coco',               'CEREAL',    'pt-AO', 'AO', 186,  3.0, 25.0,  8.0, 1.0, 'CURATED', false, 0.70),
    ('Mufete de peixe',              'mufete de peixe',             'PREPARED',  'pt-AO', 'AO', 165, 14.0,  9.0,  7.5, 2.5, 'CURATED', false, 0.55),
    ('Banana-pão cozida',            'banana-pao cozida',           'TUBER',     'pt-AO', 'AO', 178,  1.5, 40.0,  0.3, 2.0, 'CURATED', false, 0.75),
    ('Feijão manteiga cozido',       'feijao manteiga cozido',      'LEGUME',    'pt-AO', 'AO', 122,  7.0, 19.0,  0.8, 7.0, 'CURATED', false, 0.80),
    ('Fumbwa (espinafre selvagem)',  'fumbwa (espinafre selvagem)', 'VEGETABLE', 'pt-AO', 'AO',  42,  4.0,  5.0,  0.6, 3.0, 'CURATED', false, 0.60),
    ('Quiabo cozido',                'quiabo cozido',               'VEGETABLE', 'pt-AO', 'AO',  32,  1.9,  6.0,  0.2, 3.2, 'CURATED', false, 0.85),
    ('Ginguba torrada (amendoim)',   'ginguba torrada (amendoim)',  'LEGUME',    'pt-AO', 'AO', 567, 25.8, 16.1, 49.2, 8.5, 'CURATED', false, 0.90),
    ('Óleo de palma (dendém)',       'oleo de palma (dendem)',      'FAT',       'pt-AO', 'AO', 884,  0.0,  0.0,100.0, 0.0, 'CURATED', false, 0.95),
    ('Farinha de mandioca',          'farinha de mandioca',         'CEREAL',    'pt-AO', 'AO', 357,  1.6, 85.0,  0.4, 3.0, 'CURATED', false, 0.85),
    ('Peixe seco (carapau)',         'peixe seco (carapau)',        'FISH',      'pt-AO', 'AO', 290, 60.0,  0.0,  6.0, 0.0, 'CURATED', false, 0.65),
    ('Frango grelhado',              'frango grelhado',             'MEAT',      'pt-AO', 'AO', 165, 31.0,  0.0,  3.6, 0.0, 'CURATED', false, 0.90),
    ('Ovos mexidos',                 'ovos mexidos',                'EGG',       'pt-AO', 'AO', 149, 10.0,  1.6, 11.0, 0.0, 'CURATED', false, 0.85),
    ('Salada de tomate e cebola',    'salada de tomate e cebola',   'VEGETABLE', 'pt-AO', 'AO',  38,  1.2,  6.0,  1.0, 1.5, 'CURATED', false, 0.80),
    ('Kissangua',                    'kissangua',                   'BEVERAGE',  'pt-AO', 'AO',  45,  0.4, 10.5,  0.1, 0.3, 'CURATED', false, 0.60),
    ('Múcua (fruto do embondeiro)',  'mucua (fruto do embondeiro)', 'FRUIT',     'pt-AO', 'AO',  65,  2.0, 14.0,  0.3, 1.0, 'CURATED', false, 0.60),
    ('Batata-doce cozida',           'batata-doce cozida',          'TUBER',     'pt-AO', 'AO',  86,  1.6, 20.0,  0.1, 3.0, 'CURATED', false, 0.90),
    ('Pão caseiro',                  'pao caseiro',                 'CEREAL',    'pt-AO', 'AO', 265,  9.0, 49.0,  3.2, 2.5, 'CURATED', false, 0.75),
    ('Esparguete cozido',            'esparguete cozido',           'CEREAL',    'pt-AO', 'AO', 158,  5.8, 30.9,  0.9, 1.8, 'CURATED', false, 0.90),
    ('Abacate',                      'abacate',                     'FRUIT',     'pt-AO', 'AO', 160,  2.0,  8.5, 14.7, 6.7, 'CURATED', false, 0.90),
    ('Banana prata',                 'banana prata',                'FRUIT',     'pt-AO', 'AO',  89,  1.1, 22.8,  0.3, 2.6, 'CURATED', false, 0.90),
    ('Leite em pó integral',         'leite em po integral',        'DAIRY',     'pt-AO', 'AO', 496, 26.3, 38.4, 26.7, 0.0, 'CURATED', false, 0.90),
    ('Sopa de feijão',               'sopa de feijao',              'PREPARED',  'pt-AO', 'AO',  88,  5.0, 12.0,  2.0, 4.0, 'CURATED', false, 0.65)
on conflict (name_normalized, region) do nothing;

-- Household portions. The first measure listed per dish is its default.
insert into food_servings (food_id, label, grams, is_default)
select f.id, s.label, s.grams, s.is_default
from (values
    ('funge de bombo',              '1 concha',            180::double precision, true),
    ('funge de bombo',              '1 prato raso',        350::double precision, false),
    ('funge de milho',              '1 concha',            180::double precision, true),
    ('funge de milho',              '1 prato raso',        350::double precision, false),
    ('bombo cozido (mandioca)',     '1 unidade média',     120::double precision, true),
    ('mandioca frita',              '1 porção',            100::double precision, true),
    ('kizaca (folhas de mandioca)', '1 concha',            150::double precision, true),
    ('calulu de peixe',             '1 prato',             350::double precision, true),
    ('muamba de galinha',           '1 prato',             350::double precision, true),
    ('feijao de oleo de palma',     '1 concha',            150::double precision, true),
    ('arroz de coco',               '1 concha',            160::double precision, true),
    ('mufete de peixe',             '1 prato',             380::double precision, true),
    ('banana-pao cozida',           '1 fatia',             100::double precision, true),
    ('feijao manteiga cozido',      '1 concha',            150::double precision, true),
    ('fumbwa (espinafre selvagem)', '1 concha',            120::double precision, true),
    ('quiabo cozido',               '1 porção',            100::double precision, true),
    ('ginguba torrada (amendoim)',  '1 punhado',            30::double precision, true),
    ('oleo de palma (dendem)',      '1 colher de sopa',     15::double precision, true),
    ('farinha de mandioca',         '1 colher de sopa',     12::double precision, true),
    ('peixe seco (carapau)',        '1 unidade',            60::double precision, true),
    ('frango grelhado',             '1 peito',             150::double precision, true),
    ('ovos mexidos',                '1 ovo',                50::double precision, true),
    ('salada de tomate e cebola',   '1 porção',            150::double precision, true),
    ('kissangua',                   '1 copo',              250::double precision, true),
    ('mucua (fruto do embondeiro)', '1 unidade',           100::double precision, true),
    ('batata-doce cozida',          '1 unidade',           150::double precision, true),
    ('pao caseiro',                 '1 pão',                80::double precision, true),
    ('esparguete cozido',           '1 prato',             250::double precision, true),
    ('abacate',                     '1/2 unidade',         100::double precision, true),
    ('banana prata',                '1 unidade',           100::double precision, true),
    ('leite em po integral',        '1 colher de sopa',     10::double precision, true),
    ('sopa de feijao',              '1 tigela',            300::double precision, true)
) as s(food_name, label, grams, is_default)
join food_items f on f.name_normalized = s.food_name
where not exists (
    select 1 from food_servings existing
    where existing.food_id = f.id and existing.label = s.label
);

-- Every food can always be entered in grams, even when no household measure is known.
insert into food_servings (food_id, label, grams, is_default)
select f.id, '100 g', 100, false
from food_items f
where not exists (
    select 1 from food_servings existing
    where existing.food_id = f.id and existing.label = '100 g'
);

-- Alternative names people actually type and say.
insert into food_synonyms (food_id, term)
select f.id, s.term
from (values
    ('funge de bombo',  'funga'),
    ('funge de bombo',  'papa de mandioca'),
    ('funge de milho',  'papa de milho'),
    ('bombo cozido (mandioca)', 'mandioca cozida'),
    ('bombo cozido (mandioca)', 'cassava'),
    ('feijao de oleo de palma', 'feijao de dendem'),
    ('kissangua',       'cassangola'),
    ('ginguba torrada (amendoim)', 'amendoim torrado'),
    ('mucua (fruto do embondeiro)', 'embondeiro')
) as s(food_name, term)
join food_items f on f.name_normalized = s.food_name
on conflict (food_id, term) do nothing;
