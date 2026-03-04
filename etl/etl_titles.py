import json
import os
import time
import psycopg2, psycopg2.extras
import pymongo
import tqdm

# ── 1. Database Config ──
# Set these environment variables before running (see .env.example)
PG = dict(
    host=os.environ.get("PG_HOST", "localhost"),
    port=int(os.environ.get("PG_PORT", 5432)),
    dbname=os.environ.get("PG_DBNAME", "imdb_project"),
    user=os.environ.get("PG_USER", "postgres"),
    password=os.environ.get("PG_PASSWORD", ""),
)
MONGO_URI = os.environ.get("MONGO_URI", "mongodb://localhost:27017")
BATCH = 10000

# ── 2. PostgreSQL and MongoDB Connections ──
pg = psycopg2.connect(**PG)
psycopg2.extras.register_default_jsonb(pg)
cur = pg.cursor(name="title_stream")
cur.itersize = BATCH

mongo = pymongo.MongoClient(MONGO_URI)
col = mongo["imdb"]["titles"]
col.drop()
col.drop_indexes()

# ── 3. SQL Query to construct full document in PostgreSQL ──
cur.execute("""
SELECT jsonb_build_object(
  '_id', t.id,
  'primaryTitle', t.primaryTitle,
  'originalTitle', t.originalTitle,
  'type', t.titleType,
  'isAdult', t.isAdult,
  'startYear', t.startYear,
  'endYear', t.endYear,
  'runtime', t.runtimeMinutes,

  'genres', (
    SELECT jsonb_agg(trim(g.genre))
    FROM title_genre g
    WHERE g.title_id = t.id
  ),

  'ratings', (
    SELECT jsonb_build_object('avg', r.average, 'numVotes', r.votes)
    FROM rating r
    WHERE r.title_id = t.id
  ),

  'directors', (
    SELECT coalesce(jsonb_agg(d), '[]'::jsonb)
    FROM crew c, unnest(c.directors) AS d
    WHERE c.title_id = t.id
  ),

  'writers', (
    SELECT coalesce(jsonb_agg(w), '[]'::jsonb)
    FROM crew c, unnest(c.writers) AS w
    WHERE c.title_id = t.id
  ),

  'producers', (
    SELECT coalesce(jsonb_agg(p.name_id), '[]'::jsonb)
    FROM principal p
    WHERE p.title_id = t.id AND p.category = 'producer'
  ),

  'actors', (
    SELECT jsonb_agg(jsonb_build_object(
      'name_id', p.name_id,
      'ordering', p.ordering,
      'characters', 
        CASE
          WHEN p.characters IS NULL OR p.characters = '' THEN '[]'::jsonb
          ELSE (
            SELECT jsonb_agg(trim(s))
            FROM regexp_split_to_table(p.characters, ',') AS s
          )
        END
    ) ORDER BY p.ordering)
    FROM principal p
    WHERE p.title_id = t.id AND p.category IN ('actor', 'actress')
  )
) AS doc
FROM title t
ORDER BY t.id
""")

# ── 4. Insert into MongoDB ──
print("📦 Inserting into MongoDB...")
for chunk in tqdm.tqdm(iter(lambda: cur.fetchmany(BATCH), []), desc="ETL", unit="docs"):
    docs = [row[0] for row in chunk]
    col.insert_many(docs, ordered=False)
    print(f"Inserted {len(docs)} docs")

# ── 5. Recreate Indexes After Load ──
print("Rebuilding indexes...")
col.create_index("primaryTitle")
col.create_index({ "genres": 1 })
col.create_index([("ratings.avg", -1)])
col.create_index([("directors", 1)])
col.create_index([("writers", 1)])
col.create_index([("producers", 1)])
col.create_index([("actors.name_id", 1)])
col.create_index([("type", 1), ("ratings.avg", -1)])

cur.close()
pg.close()
print("ETL Complete: All documents inserted and indexes rebuilt.")
