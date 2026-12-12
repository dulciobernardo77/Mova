-- MOVA: accent-insensitive exercise search, mirroring the food catalogue.
-- `name_normalized` is written by the application (Text.normalize); this migration backfills the
-- rows seeded in V5 so the HTTP search behaves the same before and after the app writes a row.

alter table exercises add column name_normalized varchar(120);

update exercises
set name_normalized = translate(lower(name),
        'áàâãäéèêëíìîïóòôõöúùûüçñ',
        'aaaaaeeeeiiiiooooouuuucn');

alter table exercises alter column name_normalized set not null;

create index ix_exercises_name_normalized on exercises (name_normalized);
