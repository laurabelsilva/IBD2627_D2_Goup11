/*
 * D4 PostgreSQL benchmark for the Salus D4 dataset. Run on a separate D4 database.
 * One warm-up and five measured runs per query and stage.
 * In psql, \g repeats the most recently executed query.
 * @author Ana Paula Tavares 68081
 * @author Laura Silva 68469
 * @author Xiaoji Wu 59800
 */
-- If an error occurs, psql stops to avoid producing unreliable results.
\set ON_ERROR_STOP on
-- Stop if extra non-unique indexes exist: the baseline must start with
-- primary-key and unique-constraint indexes only. No indexes are dropped here.
DO $$
BEGIN
 IF EXISTS (
    SELECT 1 FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE n.nspname = 'public' AND NOT i.indisprimary AND NOT i.indisunique
 ) THEN
    RAISE EXCEPTION 'Baseline requires a fresh D4 database without extra secondary indexes';
 END IF;
END $$;
ANALYZE; -- Updates the database statistics on data distribution.


-- 1. Original queries without D4 secondary indexes.
\echo D4_SQL,Q1,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) -- Executes the query and displays the execution plan along with runtime statistics.
SELECT c.patient_id,
       p.name                    AS patient,
       COUNT(*)                  AS headache_consultations,
       MAX(c.consultation_date)  AS latest_consultation
FROM symptom s
JOIN consultation c ON c.consultation_id = s.consultation_id
JOIN person p       ON p.person_id = c.patient_id
WHERE s.name = 'Headache'
GROUP BY c.patient_id, p.name
ORDER BY headache_consultations DESC, p.name
LIMIT 10;
\echo D4_SQL,Q1,Before_Optimization,run1
\g
\echo D4_SQL,Q1,Before_Optimization,run2
\g
\echo D4_SQL,Q1,Before_Optimization,run3
\g
\echo D4_SQL,Q1,Before_Optimization,run4
\g
\echo D4_SQL,Q1,Before_Optimization,run5
\g
\echo D4_SQL,Q2,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT c.patient_id,
       pe.name AS patient,
       c.consultation_date AS date,
       c.type,
       hp.name AS homeopath,
       EXISTS (SELECT 1
               FROM patient_homeopath ph
               WHERE ph.patient_id = c.patient_id
                 AND ph.homeopath_id = c.homeopath_id) AS homeopath_is_assigned,
       pr.decision,
       m.name AS medication,
       (SELECT COUNT(*)
        FROM symptom s
        WHERE s.consultation_id = c.consultation_id) AS symptom_count,
       (SELECT array_agg(s.name ORDER BY s.symptom_id)
        FROM symptom s
        WHERE s.consultation_id = c.consultation_id) AS symptoms
FROM consultation c
JOIN person pe            ON pe.person_id = c.patient_id
JOIN person hp            ON hp.person_id = c.homeopath_id
LEFT JOIN prescription pr ON pr.consultation_id = c.consultation_id
LEFT JOIN medication m    ON m.medication_id = pr.medication_id
WHERE c.patient_id = (SELECT MIN(patient_id) FROM consultation)
ORDER BY c.consultation_date, c.type;
\echo D4_SQL,Q2,Before_Optimization,run1
\g
\echo D4_SQL,Q2,Before_Optimization,run2
\g
\echo D4_SQL,Q2,Before_Optimization,run3
\g
\echo D4_SQL,Q2,Before_Optimization,run4
\g
\echo D4_SQL,Q2,Before_Optimization,run5
\g
\echo D4_SQL,Q3,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT ph.homeopath_id,
       p.name        AS homeopath,
       COUNT(*)      AS total_patients
FROM patient_homeopath ph
JOIN person p ON p.person_id = ph.homeopath_id
GROUP BY ph.homeopath_id, p.name
ORDER BY total_patients DESC, p.name
LIMIT 10;
\echo D4_SQL,Q3,Before_Optimization,run1
\g
\echo D4_SQL,Q3,Before_Optimization,run2
\g
\echo D4_SQL,Q3,Before_Optimization,run3
\g
\echo D4_SQL,Q3,Before_Optimization,run4
\g
\echo D4_SQL,Q3,Before_Optimization,run5
\g
\echo D4_SQL,Q4,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT m.name                        AS medication,
       COUNT(*)                      AS prescriptions,
       COUNT(DISTINCT c.patient_id)  AS distinct_patients
FROM prescription pr
JOIN consultation c ON c.consultation_id = pr.consultation_id
JOIN medication m   ON m.medication_id = pr.medication_id
WHERE pr.decision = 'MEDICATE'
GROUP BY m.name
ORDER BY prescriptions DESC, m.name;
\echo D4_SQL,Q4,Before_Optimization,run1
\g
\echo D4_SQL,Q4,Before_Optimization,run2
\g
\echo D4_SQL,Q4,Before_Optimization,run3
\g
\echo D4_SQL,Q4,Before_Optimization,run4
\g
\echo D4_SQL,Q4,Before_Optimization,run5
\g
\echo D4_SQL,Q5,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT c.patient_id,
       p.name                                        AS patient,
       COUNT(*)                                      AS total_consultations,
       COUNT(*) FILTER (WHERE c.type = 'Initial')    AS initial_visits,
       COUNT(*) FILTER (WHERE c.type = 'Follow-up')  AS follow_up_visits,
       MIN(c.consultation_date)                      AS first_consultation,
       MAX(c.consultation_date)                      AS latest_consultation,
       array_agg(DISTINCT pr.decision)               AS decisions
FROM consultation c
JOIN person p             ON p.person_id = c.patient_id
LEFT JOIN prescription pr ON pr.consultation_id = c.consultation_id
GROUP BY c.patient_id, p.name
HAVING COUNT(*) > 1
ORDER BY follow_up_visits DESC, latest_consultation DESC, p.name
LIMIT 10;
\echo D4_SQL,Q5,Before_Optimization,run1
\g
\echo D4_SQL,Q5,Before_Optimization,run2
\g
\echo D4_SQL,Q5,Before_Optimization,run3
\g
\echo D4_SQL,Q5,Before_Optimization,run4
\g
\echo D4_SQL,Q5,Before_Optimization,run5
\g
\echo D4_SQL,Q6,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT pe.name              AS participant,
       s.topic              AS session,
       s.session_date,
       r.recording_url,
       MAX(r.available_until) AS available_until
FROM purchase pur
JOIN payment pay    ON pay.purchase_id = pur.purchase_id
JOIN enrollment e   ON e.purchase_id = pur.purchase_id
JOIN session s      ON s.session_id = e.session_id
                    OR s.cycle_id   = e.cycle_id
JOIN recording r    ON r.session_id = s.session_id
JOIN person pe      ON pe.person_id = pur.participant_id
WHERE DATE '2024-02-01' BETWEEN r.available_from AND r.available_until
GROUP BY pur.participant_id, s.session_id, pe.name, s.topic,
         s.session_date, r.recording_url
ORDER BY pe.name, s.session_date
LIMIT 10;
\echo D4_SQL,Q6,Before_Optimization,run1
\g
\echo D4_SQL,Q6,Before_Optimization,run2
\g
\echo D4_SQL,Q6,Before_Optimization,run3
\g
\echo D4_SQL,Q6,Before_Optimization,run4
\g
\echo D4_SQL,Q6,Before_Optimization,run5
\g
\echo D4_SQL,Q7,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT tp.training_program_id,
       tp.name                 AS training_program,
       SUM(pur.total_amount)   AS total_revenue,
       COUNT(*)                AS paid_purchases
FROM purchase pur
JOIN payment pay         ON pay.purchase_id = pur.purchase_id
JOIN enrollment e        ON e.purchase_id = pur.purchase_id
LEFT JOIN session es     ON es.session_id = e.session_id
JOIN cycle cy            ON cy.cycle_id = COALESCE(e.cycle_id, es.cycle_id)
JOIN training_program tp ON tp.training_program_id = cy.training_program_id
GROUP BY tp.training_program_id, tp.name
ORDER BY total_revenue DESC;
\echo D4_SQL,Q7,Before_Optimization,run1
\g
\echo D4_SQL,Q7,Before_Optimization,run2
\g
\echo D4_SQL,Q7,Before_Optimization,run3
\g
\echo D4_SQL,Q7,Before_Optimization,run4
\g
\echo D4_SQL,Q7,Before_Optimization,run5
\g
\echo D4_SQL,Q8,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT tp.training_program_id,
       tp.name                            AS programme,
       COUNT(*)                           AS pending_purchases,
       SUM(pur.total_amount)              AS outstanding_amount,
       MIN(pur.purchase_date)             AS oldest_purchase_date,
       COUNT(DISTINCT pur.participant_id) AS distinct_participants,
       (ARRAY_AGG(json_build_object('purchaseId', pur.purchase_id,
           'participant', pe.name, 'amount', pur.total_amount)
           ORDER BY pur.purchase_id))[1:5] AS example_purchases
FROM purchase pur
JOIN person pe           ON pe.person_id = pur.participant_id
JOIN enrollment e        ON e.purchase_id = pur.purchase_id
JOIN cycle cy            ON cy.cycle_id = e.cycle_id
JOIN training_program tp ON tp.training_program_id = cy.training_program_id
WHERE NOT EXISTS (SELECT 1 FROM payment pay
                  WHERE pay.purchase_id = pur.purchase_id)
  AND NOT EXISTS (SELECT 1 FROM single_session_purchase ssp
                  WHERE ssp.purchase_id = pur.purchase_id)
GROUP BY tp.training_program_id, tp.name
ORDER BY outstanding_amount DESC, tp.name;
\echo D4_SQL,Q8,Before_Optimization,run1
\g
\echo D4_SQL,Q8,Before_Optimization,run2
\g
\echo D4_SQL,Q8,Before_Optimization,run3
\g
\echo D4_SQL,Q8,Before_Optimization,run4
\g
\echo D4_SQL,Q8,Before_Optimization,run5
\g
\echo D4_SQL,Q9,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH certificate_totals AS (
    SELECT cert.certificate_id, cert.participant_id, cert.training_program_id,
           COUNT(cs.session_id) AS covered_sessions
    FROM certificate cert
    LEFT JOIN certificate_session cs ON cs.certificate_id = cert.certificate_id
    GROUP BY cert.certificate_id, cert.participant_id, cert.training_program_id
)
SELECT tp.training_program_id,
       tp.name AS programme,
       COUNT(*) AS certificates_issued,
       COUNT(DISTINCT cert.participant_id) AS distinct_participants,
       SUM(cert.covered_sessions) AS total_covered_sessions,
       SUM(cert.covered_sessions) * 2 AS total_credited_hours,
       (ARRAY_AGG(json_build_object('participant', pe.name,
           'certificateId', cert.certificate_id, 'creditedHours', cert.covered_sessions * 2)
           ORDER BY cert.certificate_id))[1:5] AS examples
FROM certificate_totals cert
JOIN training_program tp ON tp.training_program_id = cert.training_program_id
JOIN person pe ON pe.person_id = cert.participant_id
GROUP BY tp.training_program_id, tp.name
ORDER BY total_credited_hours DESC, tp.name;
\echo D4_SQL,Q9,Before_Optimization,run1
\g
\echo D4_SQL,Q9,Before_Optimization,run2
\g
\echo D4_SQL,Q9,Before_Optimization,run3
\g
\echo D4_SQL,Q9,Before_Optimization,run4
\g
\echo D4_SQL,Q9,Before_Optimization,run5
\g
\echo D4_SQL,Q10,Before_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT pur.participant_id,
       pe.name                                AS participant,
       COUNT(DISTINCT tp.name) AS programme_count,
       COUNT(*)                               AS total_paid_purchases,
       array_agg(DISTINCT tp.name)            AS programmes
FROM purchase pur
JOIN payment pay         ON pay.purchase_id = pur.purchase_id
JOIN enrollment e        ON e.purchase_id = pur.purchase_id
LEFT JOIN session es     ON es.session_id = e.session_id
JOIN cycle cy            ON cy.cycle_id = COALESCE(e.cycle_id, es.cycle_id)
JOIN training_program tp ON tp.training_program_id = cy.training_program_id
JOIN person pe           ON pe.person_id = pur.participant_id
GROUP BY pur.participant_id, pe.name
HAVING COUNT(DISTINCT tp.name) > 1
ORDER BY programme_count DESC, pe.name
LIMIT 10;
\echo D4_SQL,Q10,Before_Optimization,run1
\g
\echo D4_SQL,Q10,Before_Optimization,run2
\g
\echo D4_SQL,Q10,Before_Optimization,run3
\g
\echo D4_SQL,Q10,Before_Optimization,run4
\g
\echo D4_SQL,Q10,Before_Optimization,run5
\g

-- 2. Rewrites without D4 secondary indexes.
\echo D4_SQL,Q1,After_Rewriting_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH headache_counts AS (
    SELECT c.patient_id, COUNT(*) AS headache_consultations,
           MAX(c.consultation_date) AS latest_consultation
    FROM symptom s
    JOIN consultation c ON c.consultation_id = s.consultation_id
    WHERE s.name = 'Headache'
    GROUP BY c.patient_id
)
SELECT h.patient_id, p.name AS patient, h.headache_consultations, h.latest_consultation
FROM headache_counts h
JOIN person p ON p.person_id = h.patient_id
ORDER BY h.headache_consultations DESC, p.name
LIMIT 10;
\echo D4_SQL,Q1,After_Rewriting_Only,run1
\g
\echo D4_SQL,Q1,After_Rewriting_Only,run2
\g
\echo D4_SQL,Q1,After_Rewriting_Only,run3
\g
\echo D4_SQL,Q1,After_Rewriting_Only,run4
\g
\echo D4_SQL,Q1,After_Rewriting_Only,run5
\g
\echo D4_SQL,Q5,After_Rewriting_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH visit_counts AS (
    SELECT c.patient_id, COUNT(*) AS total_consultations,
           COUNT(*) FILTER (WHERE c.type = 'Initial') AS initial_visits,
           COUNT(*) FILTER (WHERE c.type = 'Follow-up') AS follow_up_visits,
           MIN(c.consultation_date) AS first_consultation,
           MAX(c.consultation_date) AS latest_consultation,
           ARRAY_AGG(DISTINCT pr.decision) AS decisions
    FROM consultation c
    LEFT JOIN prescription pr ON pr.consultation_id = c.consultation_id
    GROUP BY c.patient_id
    HAVING COUNT(*) > 1
)
SELECT v.patient_id, p.name AS patient, v.total_consultations, v.initial_visits,
       v.follow_up_visits, v.first_consultation, v.latest_consultation, v.decisions
FROM visit_counts v JOIN person p ON p.person_id = v.patient_id
ORDER BY v.follow_up_visits DESC, v.latest_consultation DESC, p.name
LIMIT 10;
\echo D4_SQL,Q5,After_Rewriting_Only,run1
\g
\echo D4_SQL,Q5,After_Rewriting_Only,run2
\g
\echo D4_SQL,Q5,After_Rewriting_Only,run3
\g
\echo D4_SQL,Q5,After_Rewriting_Only,run4
\g
\echo D4_SQL,Q5,After_Rewriting_Only,run5
\g
\echo D4_SQL,Q6,After_Rewriting_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH available_sessions AS (
    SELECT s.session_id, s.cycle_id, s.topic, s.session_date,
           r.recording_url, r.available_until
    FROM recording r JOIN session s ON s.session_id = r.session_id
    WHERE DATE '2024-02-01' BETWEEN r.available_from AND r.available_until
), paid_access AS (
    SELECT pur.participant_id, a.session_id, a.topic, a.session_date,
           a.recording_url, a.available_until
    FROM available_sessions a JOIN enrollment e ON e.session_id = a.session_id
    JOIN purchase pur ON pur.purchase_id = e.purchase_id
    JOIN payment pay ON pay.purchase_id = pur.purchase_id
    UNION ALL
    SELECT pur.participant_id, a.session_id, a.topic, a.session_date,
           a.recording_url, a.available_until
    FROM available_sessions a JOIN enrollment e ON e.cycle_id = a.cycle_id
    JOIN purchase pur ON pur.purchase_id = e.purchase_id
    JOIN payment pay ON pay.purchase_id = pur.purchase_id
)
SELECT pe.name AS participant, a.topic AS session, a.session_date,
       a.recording_url, MAX(a.available_until) AS available_until
FROM paid_access a JOIN person pe ON pe.person_id = a.participant_id
GROUP BY a.participant_id, a.session_id, pe.name, a.topic, a.session_date, a.recording_url
ORDER BY pe.name, a.session_date
LIMIT 10;
\echo D4_SQL,Q6,After_Rewriting_Only,run1
\g
\echo D4_SQL,Q6,After_Rewriting_Only,run2
\g
\echo D4_SQL,Q6,After_Rewriting_Only,run3
\g
\echo D4_SQL,Q6,After_Rewriting_Only,run4
\g
\echo D4_SQL,Q6,After_Rewriting_Only,run5
\g
\echo D4_SQL,Q7,After_Rewriting_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH paid_cycles AS (
    SELECT pur.total_amount, e.cycle_id
    FROM purchase pur JOIN payment pay ON pay.purchase_id = pur.purchase_id
    JOIN enrollment e ON e.purchase_id = pur.purchase_id
    WHERE e.cycle_id IS NOT NULL
    UNION ALL
    SELECT pur.total_amount, s.cycle_id
    FROM purchase pur JOIN payment pay ON pay.purchase_id = pur.purchase_id
    JOIN enrollment e ON e.purchase_id = pur.purchase_id
    JOIN session s ON s.session_id = e.session_id
    WHERE e.session_id IS NOT NULL
)
SELECT tp.training_program_id, tp.name AS training_program,
       SUM(pc.total_amount) AS total_revenue, COUNT(*) AS paid_purchases
FROM paid_cycles pc JOIN cycle cy ON cy.cycle_id = pc.cycle_id
JOIN training_program tp ON tp.training_program_id = cy.training_program_id
GROUP BY tp.training_program_id, tp.name
ORDER BY total_revenue DESC;
\echo D4_SQL,Q7,After_Rewriting_Only,run1
\g
\echo D4_SQL,Q7,After_Rewriting_Only,run2
\g
\echo D4_SQL,Q7,After_Rewriting_Only,run3
\g
\echo D4_SQL,Q7,After_Rewriting_Only,run4
\g
\echo D4_SQL,Q7,After_Rewriting_Only,run5
\g
\echo D4_SQL,Q10,After_Rewriting_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH paid_programmes AS (
    SELECT pur.participant_id, tp.training_program_id, tp.name AS programme
    FROM purchase pur JOIN payment pay ON pay.purchase_id = pur.purchase_id
    JOIN enrollment e ON e.purchase_id = pur.purchase_id
    LEFT JOIN session es ON es.session_id = e.session_id
    JOIN cycle cy ON cy.cycle_id = COALESCE(e.cycle_id, es.cycle_id)
    JOIN training_program tp ON tp.training_program_id = cy.training_program_id
), participant_totals AS (
    SELECT participant_id, COUNT(DISTINCT programme) AS programme_count,
           COUNT(*) AS total_paid_purchases, ARRAY_AGG(DISTINCT programme) AS programmes
    FROM paid_programmes
    GROUP BY participant_id
    HAVING COUNT(DISTINCT programme) > 1
)
SELECT pt.participant_id, pe.name AS participant, pt.programme_count,
       pt.total_paid_purchases, pt.programmes
FROM participant_totals pt JOIN person pe ON pe.person_id = pt.participant_id
ORDER BY pt.programme_count DESC, pe.name
LIMIT 10;
\echo D4_SQL,Q10,After_Rewriting_Only,run1
\g
\echo D4_SQL,Q10,After_Rewriting_Only,run2
\g
\echo D4_SQL,Q10,After_Rewriting_Only,run3
\g
\echo D4_SQL,Q10,After_Rewriting_Only,run4
\g
\echo D4_SQL,Q10,After_Rewriting_Only,run5
\g

-- 3. Add the candidate B-tree indexes and measure the original queries.
\ir indexes.sql
\echo D4_SQL,Q1,After_Index_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT c.patient_id,
       p.name                    AS patient,
       COUNT(*)                  AS headache_consultations,
       MAX(c.consultation_date)  AS latest_consultation
FROM symptom s
JOIN consultation c ON c.consultation_id = s.consultation_id
JOIN person p       ON p.person_id = c.patient_id
WHERE s.name = 'Headache'
GROUP BY c.patient_id, p.name
ORDER BY headache_consultations DESC, p.name
LIMIT 10;
\echo D4_SQL,Q1,After_Index_Only,run1
\g
\echo D4_SQL,Q1,After_Index_Only,run2
\g
\echo D4_SQL,Q1,After_Index_Only,run3
\g
\echo D4_SQL,Q1,After_Index_Only,run4
\g
\echo D4_SQL,Q1,After_Index_Only,run5
\g
\echo D4_SQL,Q5,After_Index_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT c.patient_id,
       p.name                                        AS patient,
       COUNT(*)                                      AS total_consultations,
       COUNT(*) FILTER (WHERE c.type = 'Initial')    AS initial_visits,
       COUNT(*) FILTER (WHERE c.type = 'Follow-up')  AS follow_up_visits,
       MIN(c.consultation_date)                      AS first_consultation,
       MAX(c.consultation_date)                      AS latest_consultation,
       array_agg(DISTINCT pr.decision)               AS decisions
FROM consultation c
JOIN person p             ON p.person_id = c.patient_id
LEFT JOIN prescription pr ON pr.consultation_id = c.consultation_id
GROUP BY c.patient_id, p.name
HAVING COUNT(*) > 1
ORDER BY follow_up_visits DESC, latest_consultation DESC, p.name
LIMIT 10;
\echo D4_SQL,Q5,After_Index_Only,run1
\g
\echo D4_SQL,Q5,After_Index_Only,run2
\g
\echo D4_SQL,Q5,After_Index_Only,run3
\g
\echo D4_SQL,Q5,After_Index_Only,run4
\g
\echo D4_SQL,Q5,After_Index_Only,run5
\g
\echo D4_SQL,Q6,After_Index_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT pe.name              AS participant,
       s.topic              AS session,
       s.session_date,
       r.recording_url,
       MAX(r.available_until) AS available_until
FROM purchase pur
JOIN payment pay    ON pay.purchase_id = pur.purchase_id
JOIN enrollment e   ON e.purchase_id = pur.purchase_id
JOIN session s      ON s.session_id = e.session_id
                    OR s.cycle_id   = e.cycle_id
JOIN recording r    ON r.session_id = s.session_id
JOIN person pe      ON pe.person_id = pur.participant_id
WHERE DATE '2024-02-01' BETWEEN r.available_from AND r.available_until
GROUP BY pur.participant_id, s.session_id, pe.name, s.topic,
         s.session_date, r.recording_url
ORDER BY pe.name, s.session_date
LIMIT 10;
\echo D4_SQL,Q6,After_Index_Only,run1
\g
\echo D4_SQL,Q6,After_Index_Only,run2
\g
\echo D4_SQL,Q6,After_Index_Only,run3
\g
\echo D4_SQL,Q6,After_Index_Only,run4
\g
\echo D4_SQL,Q6,After_Index_Only,run5
\g
\echo D4_SQL,Q7,After_Index_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT tp.training_program_id,
       tp.name                 AS training_program,
       SUM(pur.total_amount)   AS total_revenue,
       COUNT(*)                AS paid_purchases
FROM purchase pur
JOIN payment pay         ON pay.purchase_id = pur.purchase_id
JOIN enrollment e        ON e.purchase_id = pur.purchase_id
LEFT JOIN session es     ON es.session_id = e.session_id
JOIN cycle cy            ON cy.cycle_id = COALESCE(e.cycle_id, es.cycle_id)
JOIN training_program tp ON tp.training_program_id = cy.training_program_id
GROUP BY tp.training_program_id, tp.name
ORDER BY total_revenue DESC;
\echo D4_SQL,Q7,After_Index_Only,run1
\g
\echo D4_SQL,Q7,After_Index_Only,run2
\g
\echo D4_SQL,Q7,After_Index_Only,run3
\g
\echo D4_SQL,Q7,After_Index_Only,run4
\g
\echo D4_SQL,Q7,After_Index_Only,run5
\g
\echo D4_SQL,Q10,After_Index_Only,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
SELECT pur.participant_id,
       pe.name                                AS participant,
       COUNT(DISTINCT tp.name) AS programme_count,
       COUNT(*)                               AS total_paid_purchases,
       array_agg(DISTINCT tp.name)            AS programmes
FROM purchase pur
JOIN payment pay         ON pay.purchase_id = pur.purchase_id
JOIN enrollment e        ON e.purchase_id = pur.purchase_id
LEFT JOIN session es     ON es.session_id = e.session_id
JOIN cycle cy            ON cy.cycle_id = COALESCE(e.cycle_id, es.cycle_id)
JOIN training_program tp ON tp.training_program_id = cy.training_program_id
JOIN person pe           ON pe.person_id = pur.participant_id
GROUP BY pur.participant_id, pe.name
HAVING COUNT(DISTINCT tp.name) > 1
ORDER BY programme_count DESC, pe.name
LIMIT 10;
\echo D4_SQL,Q10,After_Index_Only,run1
\g
\echo D4_SQL,Q10,After_Index_Only,run2
\g
\echo D4_SQL,Q10,After_Index_Only,run3
\g
\echo D4_SQL,Q10,After_Index_Only,run4
\g
\echo D4_SQL,Q10,After_Index_Only,run5
\g

-- 4. Rewritten queries with the same candidate indexes.
\echo D4_SQL,Q1,After_Full_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH headache_counts AS (
    SELECT c.patient_id, COUNT(*) AS headache_consultations,
           MAX(c.consultation_date) AS latest_consultation
    FROM symptom s
    JOIN consultation c ON c.consultation_id = s.consultation_id
    WHERE s.name = 'Headache'
    GROUP BY c.patient_id
)
SELECT h.patient_id, p.name AS patient, h.headache_consultations, h.latest_consultation
FROM headache_counts h
JOIN person p ON p.person_id = h.patient_id
ORDER BY h.headache_consultations DESC, p.name
LIMIT 10;
\echo D4_SQL,Q1,After_Full_Optimization,run1
\g
\echo D4_SQL,Q1,After_Full_Optimization,run2
\g
\echo D4_SQL,Q1,After_Full_Optimization,run3
\g
\echo D4_SQL,Q1,After_Full_Optimization,run4
\g
\echo D4_SQL,Q1,After_Full_Optimization,run5
\g
\echo D4_SQL,Q5,After_Full_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH visit_counts AS (
    SELECT c.patient_id, COUNT(*) AS total_consultations,
           COUNT(*) FILTER (WHERE c.type = 'Initial') AS initial_visits,
           COUNT(*) FILTER (WHERE c.type = 'Follow-up') AS follow_up_visits,
           MIN(c.consultation_date) AS first_consultation,
           MAX(c.consultation_date) AS latest_consultation,
           ARRAY_AGG(DISTINCT pr.decision) AS decisions
    FROM consultation c
    LEFT JOIN prescription pr ON pr.consultation_id = c.consultation_id
    GROUP BY c.patient_id
    HAVING COUNT(*) > 1
)
SELECT v.patient_id, p.name AS patient, v.total_consultations, v.initial_visits,
       v.follow_up_visits, v.first_consultation, v.latest_consultation, v.decisions
FROM visit_counts v JOIN person p ON p.person_id = v.patient_id
ORDER BY v.follow_up_visits DESC, v.latest_consultation DESC, p.name
LIMIT 10;
\echo D4_SQL,Q5,After_Full_Optimization,run1
\g
\echo D4_SQL,Q5,After_Full_Optimization,run2
\g
\echo D4_SQL,Q5,After_Full_Optimization,run3
\g
\echo D4_SQL,Q5,After_Full_Optimization,run4
\g
\echo D4_SQL,Q5,After_Full_Optimization,run5
\g
\echo D4_SQL,Q6,After_Full_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH available_sessions AS (
    SELECT s.session_id, s.cycle_id, s.topic, s.session_date,
           r.recording_url, r.available_until
    FROM recording r JOIN session s ON s.session_id = r.session_id
    WHERE DATE '2024-02-01' BETWEEN r.available_from AND r.available_until
), paid_access AS (
    SELECT pur.participant_id, a.session_id, a.topic, a.session_date,
           a.recording_url, a.available_until
    FROM available_sessions a JOIN enrollment e ON e.session_id = a.session_id
    JOIN purchase pur ON pur.purchase_id = e.purchase_id
    JOIN payment pay ON pay.purchase_id = pur.purchase_id
    UNION ALL
    SELECT pur.participant_id, a.session_id, a.topic, a.session_date,
           a.recording_url, a.available_until
    FROM available_sessions a JOIN enrollment e ON e.cycle_id = a.cycle_id
    JOIN purchase pur ON pur.purchase_id = e.purchase_id
    JOIN payment pay ON pay.purchase_id = pur.purchase_id
)
SELECT pe.name AS participant, a.topic AS session, a.session_date,
       a.recording_url, MAX(a.available_until) AS available_until
FROM paid_access a JOIN person pe ON pe.person_id = a.participant_id
GROUP BY a.participant_id, a.session_id, pe.name, a.topic, a.session_date, a.recording_url
ORDER BY pe.name, a.session_date
LIMIT 10;
\echo D4_SQL,Q6,After_Full_Optimization,run1
\g
\echo D4_SQL,Q6,After_Full_Optimization,run2
\g
\echo D4_SQL,Q6,After_Full_Optimization,run3
\g
\echo D4_SQL,Q6,After_Full_Optimization,run4
\g
\echo D4_SQL,Q6,After_Full_Optimization,run5
\g
\echo D4_SQL,Q7,After_Full_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH paid_cycles AS (
    SELECT pur.total_amount, e.cycle_id
    FROM purchase pur JOIN payment pay ON pay.purchase_id = pur.purchase_id
    JOIN enrollment e ON e.purchase_id = pur.purchase_id
    WHERE e.cycle_id IS NOT NULL
    UNION ALL
    SELECT pur.total_amount, s.cycle_id
    FROM purchase pur JOIN payment pay ON pay.purchase_id = pur.purchase_id
    JOIN enrollment e ON e.purchase_id = pur.purchase_id
    JOIN session s ON s.session_id = e.session_id
    WHERE e.session_id IS NOT NULL
)
SELECT tp.training_program_id, tp.name AS training_program,
       SUM(pc.total_amount) AS total_revenue, COUNT(*) AS paid_purchases
FROM paid_cycles pc JOIN cycle cy ON cy.cycle_id = pc.cycle_id
JOIN training_program tp ON tp.training_program_id = cy.training_program_id
GROUP BY tp.training_program_id, tp.name
ORDER BY total_revenue DESC;
\echo D4_SQL,Q7,After_Full_Optimization,run1
\g
\echo D4_SQL,Q7,After_Full_Optimization,run2
\g
\echo D4_SQL,Q7,After_Full_Optimization,run3
\g
\echo D4_SQL,Q7,After_Full_Optimization,run4
\g
\echo D4_SQL,Q7,After_Full_Optimization,run5
\g
\echo D4_SQL,Q10,After_Full_Optimization,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON)
WITH paid_programmes AS (
    SELECT pur.participant_id, tp.training_program_id, tp.name AS programme
    FROM purchase pur JOIN payment pay ON pay.purchase_id = pur.purchase_id
    JOIN enrollment e ON e.purchase_id = pur.purchase_id
    LEFT JOIN session es ON es.session_id = e.session_id
    JOIN cycle cy ON cy.cycle_id = COALESCE(e.cycle_id, es.cycle_id)
    JOIN training_program tp ON tp.training_program_id = cy.training_program_id
), participant_totals AS (
    SELECT participant_id, COUNT(DISTINCT programme) AS programme_count,
           COUNT(*) AS total_paid_purchases, ARRAY_AGG(DISTINCT programme) AS programmes
    FROM paid_programmes
    GROUP BY participant_id
    HAVING COUNT(DISTINCT programme) > 1
)
SELECT pt.participant_id, pe.name AS participant, pt.programme_count,
       pt.total_paid_purchases, pt.programmes
FROM participant_totals pt JOIN person pe ON pe.person_id = pt.participant_id
ORDER BY pt.programme_count DESC, pe.name
LIMIT 10;
\echo D4_SQL,Q10,After_Full_Optimization,run1
\g
\echo D4_SQL,Q10,After_Full_Optimization,run2
\g
\echo D4_SQL,Q10,After_Full_Optimization,run3
\g
\echo D4_SQL,Q10,After_Full_Optimization,run4
\g
\echo D4_SQL,Q10,After_Full_Optimization,run5
\g

-- 5. Compare B-tree and Hash indexes for the same equality lookup.
\echo D4_SQL,Btree_Trial,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Btree_Trial,run1
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Btree_Trial,run2
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Btree_Trial,run3
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Btree_Trial,run4
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Btree_Trial,run5
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
DROP INDEX idx_ana_purchase_participant;
CREATE INDEX idx_ana_hash_trial ON purchase USING hash (participant_id);
ANALYZE purchase;
\echo D4_SQL,Hash_Trial,warmup
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Hash_Trial,run1
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Hash_Trial,run2
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Hash_Trial,run3
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Hash_Trial,run4
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
\echo D4_SQL,Hash_Trial,run5
EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) SELECT purchase_id, purchase_date, total_amount FROM purchase WHERE participant_id = 1;
DROP INDEX idx_ana_hash_trial;
CREATE INDEX idx_ana_purchase_participant ON purchase (participant_id, purchase_id);
ANALYZE purchase;
