# IMDb Data Analytics

End-to-end data analytics pipeline for the IMDb dataset: relational schema design (PostgreSQL), ETL to MongoDB, and analytical queries.

## Tech Stack
- **Databases**: PostgreSQL, MongoDB
- **Languages/Tools**: Python 3 (psycopg2, pymongo, tqdm), Jupyter Notebooks

## Project Structure
- `schema/`: PostgreSQL schema and loading scripts.
- `etl/`: Python scripts for PostgreSQL to MongoDB ETL.
- `queries/`: SQL queries for analytical questions.
- `scripts/`: Python/MongoDB implementation of the same queries.
- `notebooks/`: Itemset mining experiments.
- `output/`: Sample query and mining results.

## Setup & Usage

### 1. Load Relational Data
Edit `schema/imdb_loader.sql` to update the `\copy` paths to your local IMDb TSV files, then run:
```bash
psql -d imdb_project -f schema/imdb_loader.sql
```

### 2. Run ETL
Set your database credentials and run the ETL scripts:
```bash
export PG_PASSWORD="your_password"
python etl/etl_titles.py
python etl/etl_names.py
```

### 3. Run Queries
- **SQL**: `psql -d imdb_project -f queries/analytical_queries.sql`
- **MongoDB**: `python scripts/run_mongo_queries.py`

## License
MIT
