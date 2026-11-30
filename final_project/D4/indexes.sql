/*
 * Candidate B-tree indexes for the five selected D4 queries.
 * Run only after collecting the original baseline.
 *
 * @author Ana Paula Tavares 68081
 * @author Laura Silva 68469
 * @author Xiaoji Wu 59800
 */

CREATE INDEX IF NOT EXISTS idx_ana_symptom_name_consultation
    ON symptom (name, consultation_id);
CREATE INDEX IF NOT EXISTS idx_ana_consultation_patient_date
    ON consultation (patient_id, consultation_date);
CREATE INDEX IF NOT EXISTS idx_ana_consultation_type_patient
    ON consultation (type, patient_id);
CREATE INDEX IF NOT EXISTS idx_ana_purchase_participant
    ON purchase (participant_id, purchase_id);
CREATE INDEX IF NOT EXISTS idx_ana_enrollment_cycle_purchase
    ON enrollment (cycle_id, purchase_id);
CREATE INDEX IF NOT EXISTS idx_ana_enrollment_session_purchase
    ON enrollment (session_id, purchase_id);
CREATE INDEX IF NOT EXISTS idx_ana_session_cycle
    ON session (cycle_id, session_id);
CREATE INDEX IF NOT EXISTS idx_ana_recording_availability
    ON recording (available_from, available_until, session_id);

-- Por defeito, o PostgreSQL cria um índice B-tree
--`ANALYZE` updates PostgreSQL's statistics about the data in a table,
-- which the query optimizer uses to choose an appropriate execution plan.
ANALYZE symptom;
ANALYZE consultation;
ANALYZE purchase;
ANALYZE enrollment;
ANALYZE session;
ANALYZE recording;


/* Optional cleanup in the D4 test database:
DROP INDEX IF EXISTS idx_ana_symptom_name_consultation;
DROP INDEX IF EXISTS idx_ana_consultation_patient_date;
DROP INDEX IF EXISTS idx_ana_consultation_type_patient;
DROP INDEX IF EXISTS idx_ana_purchase_participant;
DROP INDEX IF EXISTS idx_ana_enrollment_cycle_purchase;
DROP INDEX IF EXISTS idx_ana_enrollment_session_purchase;
DROP INDEX IF EXISTS idx_ana_session_cycle;
DROP INDEX IF EXISTS idx_ana_recording_availability;
*/
