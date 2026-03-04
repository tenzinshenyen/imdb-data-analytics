-- ==========================================
-- IMDb Phase 3 Queries (a–f)
-- ==========================================

-- a. Number of invalid Title_Actor relationships with respect to characters
SELECT COUNT(*) AS invalid_actor_entries
FROM title_actor
WHERE (character IS NULL OR character = '');

-- ==========================================

-- b. Alive actors whose name starts with “Phi” and did not participate in any title in 2014
SELECT n.id, n.name
FROM name n
WHERE n.name LIKE 'Phi%'
  AND n.deathyear IS NULL
  AND n.birthyear IS NOT NULL
  AND NOT EXISTS (
    SELECT 1
    FROM title_actor ta
    JOIN title t ON ta.title_id = t.id
    WHERE ta.actor_id = n.id
      AND t.startYear = 2014
  );

-- ==========================================

-- c. Producers who have produced the most talk shows in 2017 and whose name contains “Gill”
SELECT n.id, n.name, COUNT(*) AS num_talk_shows
FROM name n
JOIN title_producer tp ON tp.producer_id = n.id
JOIN title t ON t.id = tp.title_id
JOIN title_genre tg ON tg.title_id = t.id
WHERE tg.genre = 'Talk-Show'
  AND t.startYear = 2017
  AND n.name ILIKE '%Gill%'
GROUP BY n.id, n.name
ORDER BY num_talk_shows DESC;

-- ==========================================

-- d. Alive producers ordered by the greatest number of long-run titles produced
SELECT n.id, n.name, COUNT(*) AS long_run_count
FROM name n
JOIN title_producer tp ON tp.producer_id = n.id
JOIN title t ON t.id = tp.title_id
WHERE n.deathyear IS NULL
  AND n.birthyear IS NOT NULL
  AND t.runtimeMinutes > 120
GROUP BY n.id, n.name
ORDER BY long_run_count DESC;

-- ==========================================

-- e. Alive actors who have portrayed Sherlock Holmes
SELECT DISTINCT n.id, n.name
FROM name n
JOIN title_actor ta ON n.id = ta.actor_id
WHERE n.deathyear IS NULL
  AND n.birthyear IS NOT NULL
  AND ta.character ILIKE '%Sherlock Holmes%';

-- ==========================================

-- f. Sci-Fi movies directed by James Cameron and acted in by Sigourney Weaver
WITH jc_ids AS (
  SELECT id
  FROM name
  WHERE name = 'James Cameron'
),
sw_ids AS (
  SELECT id
  FROM name
  WHERE name = 'Sigourney Weaver'
)

SELECT DISTINCT
  t.id AS title_id,
  t.primaryTitle,
  t.startYear,
  ta.character,
  sw.name AS actor_name,
  jc.name AS director_name
FROM title t
JOIN title_genre tg ON tg.title_id = t.id
JOIN title_director td ON td.title_id = t.id
JOIN jc_ids j ON td.director_id = j.id
JOIN name jc ON jc.id = j.id
JOIN title_actor ta ON ta.title_id = t.id
JOIN sw_ids s ON ta.actor_id = s.id
JOIN name sw ON sw.id = s.id
WHERE t.titleType = 'movie';
