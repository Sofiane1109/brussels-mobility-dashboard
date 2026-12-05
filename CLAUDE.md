# CLAUDE.md

Instructions for Claude Code on this repository. Read this file at the start of every session.

## Project

**Brussels Mobility Dashboard**: a portfolio project (GitHub + LinkedIn) built on STIB-MIVB open data (CC BY 4.0).

```
STIB open data  →  Python collection  →  PostgreSQL (staging → dwh → analytics)  →  Power BI  →  website
```

- `collecte/`: Python scripts (`db.py`, `load_gtfs.py`, `collect_vehicles.py`).
- `sql/`: numbered SQL scripts (schemas, staging, dimensions, facts, transformations, analytics views).
- `docs/db-schema.md`: star schema, fact tables, analytics views, design choices.
- `powerbi/`: Power BI report (built by the user only, see rule 1).
- `site/`: website (phase 3).
- `ROADMAP.md`: plan and progress, in French.

## Communication

- Talk to the user **in French, simply**: they are learning. Explain new concepts and commands briefly.
- Write **code, comments, commit messages, README and docs in English** (`ROADMAP.md` stays in French).

## Rule 1: Power BI is built by the user, to learn

- Never create or modify `.pbix`, `.pbip`, `.pbit` or TMDL files, DAX measures, Power Query (M) code or report layouts.
- Never write DAX for the user, even if they ask in passing. Explain concepts, give hints, and review **their** DAX when they send it: say what is wrong and why, and let them fix it.
- Allowed: SQL views that prepare the data, documentation of the model, explaining how to connect Power BI to PostgreSQL.

## Rule 2: Git workflow

- `main` is protected: never commit or push to it. It only receives a Pull Request from `dev` at the end of each phase.
- `dev` is the integration branch. One branch per task (`feature/...`, `fix/...`, `docs/...`), always created from an up-to-date `dev`.
- Merge the finished branch into `dev` **before** creating a new one.
- Commits follow Conventional Commits, in English: `feat(etl): ...`, `fix(sql): ...`, `docs: ...`.
- At each step, tell the user clearly **when** to commit and push, with the exact commands, and briefly explain commands they may not know.
- Before every commit, run `git status` and check that `.env`, `.venv/`, `data/` and `logs/` are not staged.

## Rule 3: Protect the data

- `sql/00_run_all.sql` drops and recreates every table. **Never run it on the user's database**: it would erase the real-time snapshots already collected. To change the schema, write a migration (`ALTER TABLE`, `CREATE ... IF NOT EXISTS`, `CREATE OR REPLACE VIEW`).
- No secrets in the code: everything goes in `.env` (ignored by Git). `.env.example` only contains fake values.
- Ask the user before running any command that deletes data.

## User environment (Windows)

- **PowerShell**: one command per line, no `&&`.
- **PostgreSQL 18** on **port 5433**, database `brussels_mobility`, user `postgres`. `psql` is not in the PATH:
  `& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -p 5433 -U postgres -d brussels_mobility`
- **Python 3.14**: `py` outside the venv. Venv: `.\.venv\Scripts\Activate.ps1`, then `python` and `pip` work.
- **GTFS timetable**: downloaded manually from https://data.belgianmobility.io/en/data.html (the old direct URL returns a 404), unzipped into `data/`, then loaded with `python collecte/load_gtfs.py --file data`.
- **Real-time API**: works without a key (100 requests per day). Collection every 15 minutes through the Windows Task Scheduler (`collecte/run_collect.bat`, task "STIB vehicle collection" registered with `collecte/register_task.ps1`, log in `logs/collect.log`). The task runs only while the user is logged on (S4U "logged on or not" mode was refused with Access denied). Registering it needs the user to run the script themselves (no admin needed).

## Status (update this section when it changes)

Last checked: 2026-12-05.

- Phase 0 and phase 1 (data and SQL) are done in the database: GTFS loaded (87 lines, 2,728 stops, ~1.85 M rows in `dwh.fact_scheduled_service`), `dwh.fact_planned_vehicles`, 4 views in the `analytics` schema (`v_planned_vs_actual`, `v_line_daily_service`, `v_hourly_profile`, `v_top_stops`).
- Collection automation is live since 2026-12-05 (first scheduled snapshot at 11:30). It only runs while the user is logged on to Windows.
- Git, on 2026-12-05: `feature/sql-views`, `docs/claude-md`, `feature/collect-automation` and `fix/gtfs-url` merged into `dev`. The phase 1 Pull Request `dev` → `main` is not merged yet.
- **Known limitation**: actual vehicles are around 100 to 117 % of planned vehicles, because the API also sees vehicles waiting at the terminus or going back to the depot. Explain it on the methodology page.

## Next phases

- **Phase 2 (user only)**: Power BI report in Import mode on the `analytics` views. Claude explains and reviews, never builds (rule 1).
- **Phase 3 (Claude)**: website with a home page embedding the report ("Publish to web" from Power BI), methodology, conclusions and about pages. Responsive, deployed on GitHub Pages, Netlify or Vercel.
- **Phase 4 (Claude)**: final README (architecture, screenshots, demo link, reproduction steps), repo cleanup, LinkedIn post draft.

## Data source and license

STIB-MIVB Open Data via the Belgian Mobility Open Data Portal, CC BY 4.0. Always credit the source ("Source: STIB-MIVB – Open Data") on the report and the website.
