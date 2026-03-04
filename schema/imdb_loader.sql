-- IMDb Loader for PostgreSQL
-- Combines titles, crew, principal, ratings, genres, episodes, and akas

-- 0. FAST SETTINGS FOR THIS SESSION
SET maintenance_work_mem = '1900MB';
SET work_mem = '1024MB';
SET temp_buffers = '512MB';
SET synchronous_commit = OFF;
SET client_encoding = 'LATIN1';

-- Drop previous tables if they exist
DROP TABLE IF EXISTS name CASCADE;
DROP TABLE IF EXISTS principal CASCADE;
DROP TABLE IF EXISTS title CASCADE;
DROP TABLE IF EXISTS title_genre CASCADE;
DROP TABLE IF EXISTS rating CASCADE;
DROP TABLE IF EXISTS crew CASCADE;
DROP TABLE IF EXISTS episode CASCADE;
DROP TABLE IF EXISTS akas CASCADE;

-- 1. HELPER FUNCTIONS
CREATE OR REPLACE FUNCTION to_int_const(txt text)
RETURNS int LANGUAGE sql IMMUTABLE PARALLEL SAFE
AS $$ SELECT substring($1, 3)::int $$;

CREATE OR REPLACE FUNCTION to_int_array(txt text)
RETURNS int[] LANGUAGE sql IMMUTABLE PARALLEL SAFE
AS $$
SELECT
  CASE
    WHEN $1 IS NULL OR $1 = '\N' THEN NULL
    ELSE (
      SELECT array_agg(substring(v,3)::int)
      FROM unnest(string_to_array($1, ',')) AS v
      WHERE v <> '\N'
    )
  END
$$;

-- 2. CREATE STAGING SCHEMA
DROP SCHEMA IF EXISTS stage CASCADE;
CREATE SCHEMA stage;

-- 3. STAGING TABLES
CREATE UNLOGGED TABLE stage.name_basics (
  nconst TEXT, primaryname TEXT, birthyear INT, deathyear INT,
  primaryprofession TEXT, knownfortitles TEXT
);

CREATE UNLOGGED TABLE stage.title_basics (
  tconst TEXT, titleType TEXT, primaryTitle TEXT, originalTitle TEXT,
  isAdult INT, startYear INT, endYear INT,
  runtimeMinutes INT, genres TEXT
);

CREATE UNLOGGED TABLE stage.title_ratings (
  tconst TEXT, averageRating NUMERIC, numVotes INT
);

CREATE UNLOGGED TABLE stage.title_principals (
  tconst TEXT, ordering INT, nconst TEXT, category TEXT,
  job TEXT, characters TEXT
);

CREATE UNLOGGED TABLE stage.title_crew (
  tconst TEXT, directors TEXT, writers TEXT
);

CREATE UNLOGGED TABLE stage.title_episode (
  tconst TEXT, parentTconst TEXT, seasonNumber INT, episodeNumber INT
);

CREATE UNLOGGED TABLE stage.title_akas (
  titleId TEXT, ordering INT, title TEXT, region TEXT, language TEXT,
  types TEXT, attributes TEXT, isOriginalTitle BOOLEAN
);

-- 4. COPY IMDb TSVs INTO STAGING
\copy stage.name_basics FROM 'D:\\Information\\MS_Computer_Science\\Summer\\Introduction to Big Data\\Project\\Final\\imdb\\name.basics.tsv' WITH (FORMAT csv, DELIMITER E'\t', NULL '\N', HEADER, QUOTE E'\x01', ESCAPE E'\x01')
\copy stage.title_basics FROM 'D:\\Information\\MS_Computer_Science\\Summer\\Introduction to Big Data\\Project\\Final\\imdb\\title.basics.tsv' WITH (FORMAT csv, DELIMITER E'\t', NULL '\N', HEADER, QUOTE E'\x01', ESCAPE E'\x01')
\copy stage.title_ratings FROM 'D:\\Information\\MS_Computer_Science\\Summer\\Introduction to Big Data\\Project\\Final\\imdb\\title.ratings.tsv' WITH (FORMAT csv, DELIMITER E'\t', NULL '\N', HEADER, QUOTE E'\x01', ESCAPE E'\x01')
\copy stage.title_principals FROM 'D:\\Information\\MS_Computer_Science\\Summer\\Introduction to Big Data\\Project\\Final\\imdb\\title.principals.tsv' WITH (FORMAT csv, DELIMITER E'\t', NULL '\N', HEADER, QUOTE E'\x01', ESCAPE E'\x01')
\copy stage.title_crew FROM 'D:\\Information\\MS_Computer_Science\\Summer\\Introduction to Big Data\\Project\\Final\\imdb\\title.crew.tsv' WITH (FORMAT csv, DELIMITER E'\t', NULL '\N', HEADER, QUOTE E'\x01', ESCAPE E'\x01')
\copy stage.title_episode FROM 'D:\\Information\\MS_Computer_Science\\Summer\\Introduction to Big Data\\Project\\Final\\imdb\\title.episode.tsv' WITH (FORMAT csv, DELIMITER E'\t', NULL '\N', HEADER, QUOTE E'\x01', ESCAPE E'\x01')
\copy stage.title_akas FROM 'D:\\Information\\MS_Computer_Science\\Summer\\Introduction to Big Data\\Project\\Final\\imdb\\title.akas.tsv' WITH (FORMAT csv, DELIMITER E'\t', NULL '\N', HEADER, QUOTE E'\x01', ESCAPE E'\x01')

-- 5. FINAL NORMALIZED TABLES
CREATE TABLE title (
  id INT PRIMARY KEY,
  titleType TEXT,
  primaryTitle TEXT,
  originalTitle TEXT,
  isAdult BOOLEAN,
  startYear INT,
  endYear INT,
  runtimeMinutes INT
);

CREATE TABLE title_genre (
  title_id INT REFERENCES title(id),
  genre TEXT
);

CREATE TABLE rating (
  title_id INT PRIMARY KEY REFERENCES title(id),
  average NUMERIC,
  votes INT
);

CREATE TABLE name (
  id INT PRIMARY KEY,
  name TEXT,
  birthyear INT,
  deathyear INT
);

CREATE TABLE crew (
  title_id INT PRIMARY KEY REFERENCES title(id),
  directors INT[],
  writers INT[]
);

CREATE UNLOGGED TABLE principal (
  title_id INT,
  ordering INT,
  name_id INT,
  category TEXT,
  job TEXT,
  characters TEXT
);

CREATE TABLE episode (
  id INT PRIMARY KEY,
  parent_id INT REFERENCES title(id),
  season INT,
  episode INT
);

CREATE TABLE akas (
  id SERIAL PRIMARY KEY,
  title_id INT REFERENCES title(id),
  ordering INT,
  title TEXT,
  region TEXT,
  language TEXT,
  types TEXT,
  attributes TEXT,
  is_original BOOLEAN
);

-- 6. INSERT TRANSFORMED DATA FROM STAGING
INSERT INTO title
SELECT to_int_const(tconst), titleType, primaryTitle, originalTitle,
       isAdult::boolean, startYear, endYear, runtimeMinutes
FROM stage.title_basics
WHERE isAdult = 0;

INSERT INTO title_genre
SELECT to_int_const(tconst), unnest(string_to_array(genres, ','))
FROM stage.title_basics
WHERE isAdult = 0 AND genres IS NOT NULL AND genres <> '\N';

INSERT INTO rating
SELECT to_int_const(r.tconst), r.averageRating, r.numVotes
FROM stage.title_ratings r
JOIN title t ON t.id = to_int_const(r.tconst);

INSERT INTO name
SELECT to_int_const(nconst), primaryname, birthyear, deathyear
FROM stage.name_basics;

INSERT INTO crew
SELECT to_int_const(tconst), to_int_array(directors), to_int_array(writers)
FROM stage.title_crew
JOIN title t ON t.id = to_int_const(tconst);

BEGIN;
SET LOCAL work_mem = '1024MB';

WITH prep AS (
  SELECT to_int_const(tconst) AS title_id,
         ordering,
         to_int_const(nconst) AS name_id,
         category, job, characters
  FROM stage.title_principals
)
INSERT INTO principal
SELECT p.* FROM prep p
JOIN title t ON t.id = p.title_id
JOIN name  n ON n.id = p.name_id;

COMMIT;

INSERT INTO episode
SELECT to_int_const(tconst), to_int_const(parentTconst), seasonNumber, episodeNumber
FROM stage.title_episode
WHERE parentTconst IS NOT NULL;

INSERT INTO akas (title_id, ordering, title, region, language, types, attributes, is_original)
SELECT to_int_const(titleId), ordering, title, region, language, types, attributes, isOriginalTitle
FROM stage.title_akas
WHERE title IS NOT NULL;

-- 7. INDEXING
DROP INDEX IF EXISTS principal_title_idx;
DROP INDEX IF EXISTS principal_name_idx;

CREATE INDEX principal_title_idx ON principal(title_id);
CREATE INDEX principal_name_idx ON principal(name_id);

CREATE INDEX ON title (titleType);
CREATE INDEX ON title_genre (genre);
CREATE INDEX ON rating (average);
CREATE INDEX idx_episode_parent_id ON episode(parent_id);
CREATE INDEX idx_episode_season ON episode(season);
CREATE INDEX idx_akas_title_id ON akas(title_id);
CREATE INDEX idx_akas_region ON akas(region);
CREATE INDEX idx_akas_language ON akas(language);

-- 8. FOREIGN KEY VALIDATION
ALTER TABLE principal
  ADD CONSTRAINT fk_title FOREIGN KEY (title_id) REFERENCES title(id) NOT VALID,
  ADD CONSTRAINT fk_name  FOREIGN KEY (name_id)  REFERENCES name(id) NOT VALID;

ALTER TABLE principal VALIDATE CONSTRAINT fk_title;
ALTER TABLE principal VALIDATE CONSTRAINT fk_name;

-- 9. MAKE PRINCIPAL TABLE LOGGED
ALTER TABLE principal SET LOGGED;

-- 10. CLEANUP
DROP SCHEMA stage CASCADE;
RESET synchronous_commit;
