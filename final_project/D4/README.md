# Salus Group Database Project - D4

Introduction to Databases - Group 11 | Databases: PostgreSQL and MongoDB

## Authors

- Ana Paula Tavares - 68081
- Laura Silva - 68469
- Xiaoji Wu - 59800

## Overview

This deliverable compares the performance of ten Salus queries in PostgreSQL
and MongoDB. It also tests query rewriting and indexes for five selected
queries: Q1, Q5, Q6, Q7 and Q10.

The report explains the results, execution plans and index choices.

## Project Files

- `schema.sql` - creates the PostgreSQL tables, constraints and triggers.
- `data_d4.sql` - populates the PostgreSQL database with test data.
- `data_d4_ajustes.sql` - adjusts symptoms, medications and invoices.
- `d4_queries_sql.sql` - ten PostgreSQL queries used for the comparison.
- `mongo_baseline.js` - optional script for the original MongoDB baseline
  and plans.
- `indexes.sql`, `indexes.js` - candidate PostgreSQL and MongoDB indexes.
- `optimization.sql`, `optimization.js` - five rewritten queries for each database.
- `benchmarks.sql`, `benchmarks.js` - performance tests and execution plans.
- `benchmarks.csv` - average results for the report and charts.
- `benchmark_runs.csv` - the five individual measurements behind each average.
- `report.md` and `charts/` - analysis and comparison charts.
- `evidence_20261129/` - PostgreSQL execution plans from the reported test.
- `build_final_project.sh` - optional helper for assembling the final folder
  from the original repository; it is not needed to run the tests.

The migration uses the scripts in `D3/migration/` and `D3/mongodb/`.

## Requirements

- PostgreSQL 14 or later, including `psql` and `createdb`.
- A running MongoDB server and MongoDB Shell (`mongosh`).
- MongoDB Database Tools, including `mongoimport`.
- A terminal with Bash.

## Execution Order

1. Create a new PostgreSQL database and populate the D4 test data.
2. Migrate the same data to a new MongoDB database.
3. Run the PostgreSQL benchmark.
4. Run the MongoDB benchmark stages in order.
5. Review `benchmarks.csv`, the charts and `report.md`.

> Use new, disposable databases. `schema.sql` drops existing Salus tables in
> the selected PostgreSQL database. The migration recreates two collections in
> the selected MongoDB database and overwrites the files in `D3/generated/`.
> Back up any generated files you want to keep before migrating.

## Running with Terminal

Run the commands from the directory containing both `D3/` and `D4/`. In the
consolidated submission, this is the `final_project/` directory.

```bash
cd /path/to/final_project
```

The examples use the name `salus_d4_test` for both databases. If that name is
already in use, choose a new name and use it consistently in the commands.

### 1. Create and Populate PostgreSQL

```bash
createdb salus_d4_test

psql -X -d salus_d4_test -v ON_ERROR_STOP=1 -f D4/schema.sql
psql -X -d salus_d4_test -v ON_ERROR_STOP=1 -f D4/data_d4.sql
psql -X -d salus_d4_test -v ON_ERROR_STOP=1 -f D4/data_d4_ajustes.sql
psql -X -d salus_d4_test -v ON_ERROR_STOP=1 -c 'ANALYZE;'
```

Run the data and adjustment scripts once on the new database. `ANALYZE`
updates the statistics PostgreSQL uses when choosing query plans.

Check the main data counts:

```bash
psql -X -d salus_d4_test -c "
SELECT (SELECT COUNT(*) FROM person) AS persons,
       (SELECT COUNT(*) FROM purchase) AS purchases,
       (SELECT COUNT(*) FROM payment) AS payments,
       (SELECT COUNT(*) FROM symptom) AS symptoms;
"
```

In our PostgreSQL 14 test, the counts were **38,050 persons, 40,002 purchases,
38,623 payments and 39,331 symptoms**. The dates of the current cycle depend
on when `data_d4.sql` is run.

### 2. Migrate to MongoDB

Check that MongoDB is running:

```bash
mongosh --eval 'db.runCommand({ ping: 1 })'
```

The result should contain `{ ok: 1 }`. Then run the migration:

```bash
PGDATABASE=salus_d4_test MONGO_DB=salus_d4_test \
  bash D3/migration/migrate_from_postgres.sh
```

The script exports the PostgreSQL data, creates the MongoDB collections,
imports the documents and compares the results. The twelve consistency checks
should report `PASS`.

### 3. Run the PostgreSQL Benchmark

Run this once on the dedicated database, after loading the data and before
adding extra secondary indexes:

```bash
psql -X -qAt -d salus_d4_test -v ON_ERROR_STOP=1 \
  -f D4/benchmarks.sql > D4/postgres_benchmark_output.txt
```

The output file contains the execution plans. Choose another output filename
if you need to keep an existing file. The script runs the baseline and the
three optimization stages, then leaves the D4 candidate indexes in place.
Each query is warmed up once and measured five times.

### 4. Run the MongoDB Benchmark

The migration creates secondary indexes. For the baseline, remove them from
the **dedicated D4 test database only**:

```bash
mongosh 'mongodb://127.0.0.1:27017/salus_d4_test' --eval '
db.patient_case_files.dropIndexes();
db.participant_training_profiles.dropIndexes();
'
```

This removes the non-`_id` indexes, including the unique email indexes, from
the two test collections. It does not delete documents. Then run the stages
in this order:

```bash
mongosh 'mongodb://127.0.0.1:27017/salus_d4_test' \
  --eval 'var D4_STAGE = "baseline"' --file D4/benchmarks.js

mongosh 'mongodb://127.0.0.1:27017/salus_d4_test' \
  --eval 'var D4_STAGE = "rewriting"' --file D4/benchmarks.js

mongosh 'mongodb://127.0.0.1:27017/salus_d4_test' \
  --file D4/indexes.js

mongosh 'mongodb://127.0.0.1:27017/salus_d4_test' \
  --eval 'var D4_STAGE = "index_only"' --file D4/benchmarks.js

mongosh 'mongodb://127.0.0.1:27017/salus_d4_test' \
  --eval 'var D4_STAGE = "full"' --file D4/benchmarks.js
```

The script prints five measured times, their average and information about
the scan. To print the full execution plans, add `var D4_VERBOSE = true;` to
the corresponding `--eval` argument. Very short MongoDB times may be
reported as `0 ms` because the timer uses whole milliseconds.

The PostgreSQL and MongoDB benchmark scripts check the index state. To repeat
the complete experiment, use fresh test databases or carefully restore the
baseline index state first. Cleanup statements are in `indexes.sql` and
`indexes.js`.

### 5. Inspect the Databases

To open PostgreSQL interactively:

```bash
psql -d salus_d4_test
```

For example:

```sql
SELECT COUNT(*) FROM purchase;
```

Exit `psql` with `\q`. To open MongoDB interactively:

```bash
mongosh 'mongodb://127.0.0.1:27017/salus_d4_test'
```

For example:

```javascript
db.patient_case_files.countDocuments();
```

Exit `mongosh` with `exit`.

## Results

`benchmarks.csv`, `benchmark_runs.csv`, `report.md` and `charts/` contain one
recorded set of measurements. The PostgreSQL plans for that set are in
`evidence_20261129/`. The MongoDB run times were transcribed from the terminal
output into `benchmark_runs.csv`.

Running the benchmarks again prints new measurements; it does not update the
CSV files, report or charts automatically. Results vary with the computer,
database version, cache and data. Some indexes or rewrites can make a query
slower; see the report for the results and trade-offs.

## Final Submission

The submission includes the D4 scripts, README, report, benchmark data and
charts, and `final_project/` with D1, D2, D3 and D4. It also includes a
demonstration video of no more than five minutes.
