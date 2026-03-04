from pymongo import MongoClient
import time
import json
import os

# Connect to MongoDB
client = MongoClient("mongodb://localhost:27017")
db = client["imdb"]
titles = db["titles"]
names = db["names"]

# Directory to save outputs
os.makedirs("query_outputs", exist_ok=True)

def write_output(query_num, results, exec_time):
    file_path = f"query_outputs/query_{query_num}_output.txt"
    with open(file_path, "w", encoding="utf-8") as f:
        json.dump({
            "query": f"Query {query_num}",
            "execution_time_seconds": round(exec_time, 4),
            "documents_returned": len(results),
            "results": results
        }, f, indent=2, default=str)

def run_query(query_num, func):
    start = time.time()
    result = list(func())
    end = time.time()
    write_output(query_num, result, end - start)

# Query A
def query_a():
    return titles.aggregate([
        { "$unwind": "$actors" },
        {
            "$match": {
                "$or": [
                    { "actors.characters": { "$exists": False } },
                    { "actors.characters": { "$size": 0 } }
                ]
            }
        },
        { "$count": "invalid_actor_entries" }
    ])

# Query B
def query_b():
    alive = list(names.find({
        "name": { "$regex": "^Phi" },
        "deathYear": None,
        "birthYear": { "$ne": None }
    }, { "_id": 1 }))
    alive_ids = [a["_id"] for a in alive]

    actors_2014 = list(titles.aggregate([
        { "$match": { "startYear": 2014, "actors": { "$type": "array" } } },
        { "$unwind": "$actors" },
        { "$group": { "_id": None, "actorIds": { "$addToSet": "$actors.name_id" } } }
    ]))
    ids_2014 = actors_2014[0]["actorIds"] if actors_2014 else []
    final_ids = [i for i in alive_ids if i not in ids_2014]

    return names.find({ "_id": { "$in": final_ids } })

# Query C
def query_c():
    return titles.aggregate([
        { "$match": {
            "startYear": 2017,
            "genres": { "$in": ["Talk-Show", "Talk Show"] },
            "producers": { "$type": "array", "$ne": [] }
        }},
        { "$unwind": "$producers" },
        { "$group": {
            "_id": "$producers",
            "talkShowCount": { "$sum": 1 }
        }},
        { "$lookup": {
            "from": "names",
            "localField": "_id",
            "foreignField": "_id",
            "as": "producer_info"
        }},
        { "$unwind": "$producer_info" },
        { "$match": { "producer_info.name": { "$regex": "Gill", "$options": "i" } }},
        { "$project": {
            "producer_id": "$_id",
            "name": "$producer_info.name",
            "talkShowCount": 1,
            "_id": 0
        }},
        { "$sort": { "talkShowCount": -1 } }
    ])

# Query D
def query_d():
    return titles.aggregate([
        { "$match": {
            "runtime": { "$gt": 120 },
            "producers": { "$type": "array", "$ne": [] }
        }},
        { "$unwind": "$producers" },
        { "$group": {
            "_id": "$producers",
            "longTitleCount": { "$sum": 1 }
        }},
        { "$lookup": {
            "from": "names",
            "localField": "_id",
            "foreignField": "_id",
            "as": "producer_info"
        }},
        { "$unwind": "$producer_info" },
        { "$match": {
            "producer_info.deathYear": None,
            "producer_info.birthYear": { "$ne": None }
        }},
        { "$project": {
            "producer_id": "$_id",
            "name": "$producer_info.name",
            "longTitleCount": 1,
            "_id": 0
        }},
        { "$sort": { "longTitleCount": -1 } }
    ])

# Query E
def query_e():
    ids = list(titles.aggregate([
        { "$match": { "actors": { "$type": "array" } } },
        { "$unwind": "$actors" },
        { "$match": { "actors.characters": { "$elemMatch": { "$regex": "Sherlock Holmes", "$options": "i" }}}},
        { "$group": { "_id": "$actors.name_id" }}
    ]))
    ids = [d["_id"] for d in ids]
    return names.find({
        "_id": { "$in": ids },
        "deathYear": None,
        "birthYear": { "$ne": None }
    })

# Query F
def query_f():
    return titles.aggregate([
        { "$match": { "type": "movie" }},
        { "$unwind": "$directors" },
        { "$lookup": {
            "from": "names",
            "localField": "directors",
            "foreignField": "_id",
            "as": "director_info"
        }},
        { "$unwind": "$director_info" },
        { "$match": { "director_info.name": "James Cameron" }},
        { "$unwind": "$actors" },
        { "$lookup": {
            "from": "names",
            "localField": "actors.name_id",
            "foreignField": "_id",
            "as": "actor_info"
        }},
        { "$unwind": "$actor_info" },
        { "$match": { "actor_info.name": "Sigourney Weaver" }},
        { "$project": {
            "_id": 0,
            "title_id": "$_id",
            "primaryTitle": 1,
            "startYear": 1,
            "characters": "$actors.characters",
            "actor_name": "$actor_info.name",
            "director_name": "$director_info.name"
        }},
        { "$sort": { "startYear": 1 } }
    ])

# Execute all queries
queries = [query_a, query_b, query_c, query_d, query_e, query_f]
for i, func in enumerate(queries, start=1):
    run_query(i, func)

print("All queries completed. Check the 'query_outputs' folder.")
