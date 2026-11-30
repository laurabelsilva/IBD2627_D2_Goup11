/*
 * Salus D4 - SQL equivalents of the 10 MongoDB queries of D3 (Q1-Q10)
 * Database: salus_d4 (PostgreSQL)
 *
 * Run ONE query at a time: click inside it and press Ctrl + Enter.
 * Do NOT run the whole file with Alt + X.
 *
 * Each SQL query answers the same question as the MongoDB pipeline with
 * the same number (03_crud_and_queries.js), so the results can be compared.
 *
 * Translation key:
 *   $unwind        -> JOIN to the table of the array
 *   $match         -> WHERE (HAVING after a GROUP BY)
 *   $group         -> GROUP BY
 *   $sum: 1        -> COUNT(*)
 *   $addToSet+$size-> COUNT(DISTINCT ...)
 *   $sort / $limit -> ORDER BY / LIMIT
 */


-- =====================================================================
-- Q1. Patients with a Headache symptom (top 10 by number of consultations)
-- =====================================================================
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


-- =====================================================================
-- Q2. Clinical timeline of ONE patient (the lowest patient_id that has
--     consultations), with symptoms and the assigned-homeopath check.
--     The D4 MongoDB benchmark selects the smallest matching _id as well,
--     so both systems use the same patient even if import order changes.
-- =====================================================================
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


-- =====================================================================
-- Q3. Patient load per homeopath
-- =====================================================================
SELECT ph.homeopath_id,
       p.name        AS homeopath,
       COUNT(*)      AS total_patients
FROM patient_homeopath ph
JOIN person p ON p.person_id = ph.homeopath_id
GROUP BY ph.homeopath_id, p.name
ORDER BY total_patients DESC, p.name
LIMIT 10;


-- =====================================================================
-- Q4. Medication frequency in MEDICATE consultations
-- =====================================================================
SELECT m.name                        AS medication,
       COUNT(*)                      AS prescriptions,
       COUNT(DISTINCT c.patient_id)  AS distinct_patients
FROM prescription pr
JOIN consultation c ON c.consultation_id = pr.consultation_id
JOIN medication m   ON m.medication_id = pr.medication_id
WHERE pr.decision = 'MEDICATE'
GROUP BY m.name
ORDER BY prescriptions DESC, m.name;


-- =====================================================================
-- Q5. Follow-up histories: Initial vs Follow-up visits per patient
-- =====================================================================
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


-- =====================================================================
-- Q6. Paid recordings available on a date.
--     D3 used "today", which changes every day. For the benchmark use a FIXED
--     date in BOTH systems. Here: 2024-02-01 (recordings of cycle 1 are live).
--     A package enrollment (cycle_id) gives access to all sessions of the
--     cycle; a single-session enrollment (session_id) to one session.
-- =====================================================================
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


-- =====================================================================
-- Q7. Paid revenue by training programme
--     (single-session enrollments reach the programme through session -> cycle)
-- =====================================================================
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


-- =====================================================================
-- Q8. Unpaid package purchases per programme
--     (a package purchase is a purchase that is NOT a single-session purchase)
-- =====================================================================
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


-- =====================================================================
-- Q9. Certificates, participants and credited hours per programme
--     (Salus credits 2 training hours per covered session)
-- =====================================================================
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


-- =====================================================================
-- Q10. Participants with paid activity in more than one programme
-- =====================================================================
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


-- =====================================================================
-- CHECKS: numbers that must match (run one at a time)
-- =====================================================================

-- Q1: patients with Headache (MongoDB gave 3083)
SELECT COUNT(DISTINCT c.patient_id) AS patients_with_headache
FROM symptom s
JOIN consultation c ON c.consultation_id = s.consultation_id
WHERE s.name = 'Headache';

-- Q5: patients with more than one consultation (expected 3000)
SELECT COUNT(*) AS patients_with_more_than_one
FROM (SELECT patient_id FROM consultation
      GROUP BY patient_id HAVING COUNT(*) > 1) x;

-- Q7: the paid_purchases of all programmes must add up to the number of
-- payments (expected 38623)
SELECT COUNT(*) AS payments FROM payment;

-- Q8: unpaid package purchases (expected 689 purchases, 82680 amount)
SELECT COUNT(*) AS unpaid_packages, SUM(pur.total_amount) AS amount
FROM purchase pur
JOIN package_purchase pp ON pp.purchase_id = pur.purchase_id
WHERE NOT EXISTS (SELECT 1 FROM payment pay
                  WHERE pay.purchase_id = pur.purchase_id);

-- Q9: certificates (expected 4) and covered sessions (expected 30)
SELECT (SELECT COUNT(*) FROM certificate)         AS certificates,
       (SELECT COUNT(*) FROM certificate_session) AS covered_sessions;
