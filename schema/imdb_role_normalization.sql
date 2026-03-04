-- Create normalized table for directors
CREATE TABLE title_director (
  title_id INT REFERENCES title(id),
  director_id INT REFERENCES name(id),
  PRIMARY KEY (title_id, director_id)
);

-- Create normalized table for writers
CREATE TABLE title_writer (
  title_id INT REFERENCES title(id),
  writer_id INT REFERENCES name(id),
  PRIMARY KEY (title_id, writer_id)
);

-- Insert valid directors from crew
INSERT INTO title_director (title_id, director_id)
SELECT
  c.title_id,
  d_id
FROM crew c,
LATERAL unnest(c.directors) AS d_id
JOIN name n ON n.id = d_id;  -- Only include valid directors

-- Insert valid writers from crew
INSERT INTO title_writer (title_id, writer_id)
SELECT
  c.title_id,
  w_id
FROM crew c,
LATERAL unnest(c.writers) AS w_id
JOIN name n ON n.id = w_id;

-- Create table for actors and character roles
CREATE TABLE title_actor (
  id SERIAL PRIMARY KEY,
  title_id INT NOT NULL REFERENCES title(id),
  actor_id INT NOT NULL REFERENCES name(id),
  character TEXT
);

-- Insert actor rows with character data (from JSON array)
INSERT INTO title_actor (title_id, actor_id, character)
SELECT
  p.title_id,
  p.name_id,
  json_array_elements_text(p.characters::json) AS character
FROM principal p
JOIN name n ON n.id = p.name_id
JOIN title t ON t.id = p.title_id
WHERE p.category IN ('actor', 'actress')
  AND p.characters IS NOT NULL
  AND p.name_id IS NOT NULL
  AND p.characters <> '[]';

-- Insert actor rows with NULL or empty character info
INSERT INTO title_actor (title_id, actor_id, character)
SELECT
  p.title_id,
  p.name_id,
  NULL AS character
FROM principal p
JOIN name n ON n.id = p.name_id
JOIN title t ON t.id = p.title_id
WHERE p.category IN ('actor', 'actress')
  AND p.name_id IS NOT NULL
  AND (p.characters IS NULL OR p.characters = '[]');

-- Create indexes for efficient actor lookup
CREATE INDEX idx_title_actor_actor_id ON title_actor(actor_id);
CREATE INDEX idx_title_actor_title_id ON title_actor(title_id);
CREATE INDEX idx_title_actor_character ON title_actor(character);

-- Drop existing title_producer table if any
DROP TABLE IF EXISTS title_producer;

-- Create normalized producer table
CREATE TABLE title_producer (
  title_id INT NOT NULL REFERENCES title(id),
  producer_id INT NOT NULL REFERENCES name(id),
  PRIMARY KEY (title_id, producer_id)
);

-- Insert valid producers from principal
INSERT INTO title_producer (title_id, producer_id)
SELECT DISTINCT
  p.title_id,
  p.name_id
FROM principal p
JOIN title t ON t.id = p.title_id
JOIN name n ON n.id = p.name_id
WHERE p.category = 'producer'
  AND p.name_id IS NOT NULL;
