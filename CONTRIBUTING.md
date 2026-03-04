# Contributing to IMDb Data Analytics

Thank you for your interest in contributing! Here's how to get started.

## Local Setup

1. Fork and clone the repository
2. Install PostgreSQL 13+ and MongoDB 5+ locally
3. Install Python dependencies: `pip install -r requirements.txt`
4. Copy `.env.example` to `.env` and configure your database credentials
5. Download IMDb datasets and load the schema (see README)

## Making Changes

1. Create a feature branch: `git checkout -b feature/your-feature`
2. Make your changes
3. Verify Python files compile: `python -m py_compile <file>`
4. Commit with a clear message: `git commit -m "Add: description of change"`
5. Push and open a pull request

## Branch Naming

- `feature/` — new functionality
- `fix/` — bug fixes
- `docs/` — documentation updates
- `refactor/` — code restructuring

## Code Style

- Python: follow PEP 8
- SQL: use uppercase keywords, lowercase identifiers
- Keep queries readable with proper indentation

## Pull Requests

- Fill out the PR template completely
- Reference any related issues
- Ensure no secrets or credentials are committed
