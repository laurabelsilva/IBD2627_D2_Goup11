/*
 * D4 candidate rewrites for five selected Salus queries.
 * These queries use the Salus D4 dataset and the fixed Q6 benchmark date.
 * Compare the complete results before measuring performance.
 *
 * @author Ana Paula Tavares 68081
 * @author Laura Silva 68469
 * @author Xiaoji Wu 59800
 */

-- Q1: group matching symptoms before joining patient names.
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

-- Q5: aggregate each patient's visits before joining their name.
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

-- Q6: filter available recordings first, then split the two enrollment types.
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

-- Q7: resolve cycle IDs separately for the two enrollment types.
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

-- Q10: group paid purchases before joining participant names.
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
