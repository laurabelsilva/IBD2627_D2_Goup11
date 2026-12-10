# Salus — Improvements for the D4 Final Submission

## Improvement 1 — D2 PostgreSQL: declare integrity constraints during table creation

**Original deliverable:** D2 — relational database implementation.

**Professor's feedback (D2):** “Constraints should be included in table creation, not added later on.”

### Previous implementation

The original D2 `schema.sql` created the tables first and subsequently applied 23 `ALTER TABLE` statements. These statements set mandatory columns to `NOT NULL`, provided one default, and added ten named `CHECK`/`UNIQUE` constraints.

For example, the original code created `purchase.total_amount` without its named positive-amount constraint and added that constraint later:

```sql
CREATE TABLE purchase (
    purchase_id SERIAL PRIMARY KEY,
    purchase_date DATE NOT NULL,
    total_amount DECIMAL(8,2) NOT NULL,
    participant_id INT REFERENCES participant(participant_id)
);

ALTER TABLE purchase
    ADD CONSTRAINT chk_purchase_positive_amount
    CHECK (total_amount > 0);
```

### Correction included in the D4 consolidated version

All of these declarations have been moved into their corresponding `CREATE TABLE` statements, retaining the original column types, foreign keys, `ON DELETE` actions, `NOT NULL` requirements, defaults, named checks and unique constraints.

The corresponding portion now reads:

```sql
CREATE TABLE purchase (
    purchase_id SERIAL PRIMARY KEY,
    purchase_date DATE NOT NULL,
    total_amount DECIMAL(8,2) NOT NULL,
    participant_id INT NOT NULL REFERENCES participant(participant_id),
    CONSTRAINT chk_purchase_positive_amount CHECK (total_amount > 0)
);
```

This change applies consistently to the clinical, training and financial tables. It does **not** change business rules, the 22-table relational model, stored procedures, trigger functions, trigger definitions, or the logic of application queries. Named constraints keep their original names.

### Motivation and expected impact

The correction directly addresses the D2 feedback. It makes the schema self-contained and easier to review: each table's integrity requirements are visible at the point of creation.

It is an implementation-quality improvement, **not** a new database feature and **not** a performance optimization; no speedup is claimed.

### Files and verification

- Source schema: `schema.sql` at the repository root.
- D4 working schema: `D4/schema.sql`.
- Consolidated deliverable: `final_project/D2/schema.sql` and `final_project/D4/schema.sql`.
- Source review: 23 post-creation `ALTER TABLE` statements eliminated; ten original named constraints preserved; 22 `CREATE TABLE` declarations and all function/trigger definitions retained.
- Runtime verification (10 December 2026): The updated `D4/schema.sql` was executed in a fresh PostgreSQL 18 test database. All 22 tables were created successfully. Both `data_d4.sql` and `data_d4_ajustes.sql` completed without SQL errors. The final data counts matched the expected values: 38,050 people, 18,000 patients, 20,000 participants, 9,000 consultations, 39,331 symptoms, 40,002 purchases and 38,623 payments. PostgreSQL reported zero unvalidated constraints. The D2 `test.sql` and `negative_tests.sql` scripts and the D4 benchmark workflow were not rerun during this verification.

**Note:** The original D2/D3 submissions remain historical submissions. These changes are for the D4 final consolidated project.
