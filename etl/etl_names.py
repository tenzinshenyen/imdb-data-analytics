import json
import time
import psycopg2, psycopg2.extras
import pymongo
import tqdm

# ── 1. Database Config ──
PG = dict(
    host="localhost",
    port=5432,
    dbname="imdb_project",
    user="postgres",
    password="stella"
)
MONGO_URI = "mongodb://localhost:27017"
BATCH = 100000

# ── 2. PostgreSQL and MongoDB Connections ──
pg = psycopg2.connect(**PG)
cur = pg.cursor(name="name_stream")
cur.itersize = BATCH

mongo = pymongo.MongoClient(MONGO_URI)
col = mongo["imdb"]["names"]
col.drop()
col.drop_indexes()

# ── 3. SQL Query to retrieve names ──
cur.execute("""
SELECT id, name, birthyear, deathyear
FROM name
ORDER BY id
""")

# ── 4. Insert into MongoDB ──
print("📦 Inserting into MongoDB 'names' collection...")
for chunk in tqdm.tqdm(iter(lambda: cur.fetchmany(BATCH), []), desc="ETL (names)", unit="docs"):
    docs = []
    for row in chunk:
        _id, name, birthYear, deathYear = row
        doc = {
            "_id": _id,
            "name": name,
            "birthYear": birthYear,
            "deathYear": deathYear
        }
        docs.append(doc)

    col.insert_many(docs, ordered=False)
    print(f"✅ Inserted {len(docs)} name docs")

# ── 5. Create indexes ──
print("Creating indexes...")
col.create_index("name")
col.create_index("birthYear")
col.create_index("deathYear")

cur.close()
pg.close()
print("✅ Name collection ETL complete.")
