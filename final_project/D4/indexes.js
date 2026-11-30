/*
 * Candidate MongoDB indexes for the selected D4 queries.
 * These indexes cover array fields, so MongoDB creates multikey indexes.
 *
 * @author Ana Paula Tavares 68081
 * @author Laura Silva 68469
 * @author Xiaoji Wu 59800
 */

/* 
1. PostgreSQL creates indexes on table columns.
2. MongoDB creates indexes on document fields within a collection.
*/
db.patient_case_files.createIndex(
    { 'consultations.symptoms.name': 1 }, { name: 'idx_ana_symptom_name' }
);
db.patient_case_files.createIndex(
    { 'consultations.type': 1 }, { name: 'idx_ana_consultation_type' }
);
db.participant_training_profiles.createIndex(
    { 'purchases.paid': 1 }, { name: 'idx_ana_purchase_paid' }
);
db.participant_training_profiles.createIndex(
    { 'purchases.accessibleSessions.recording.availableFrom': 1 },
    { name: 'idx_ana_recording_from' }
);
db.participant_training_profiles.createIndex(
    { 'purchases.paid': 1, 'purchases.program.programId': 1 },
    { name: 'idx_ana_paid_program' }
);
db.participant_training_profiles.createIndex(
    { 'purchases.paid': 1, 'purchases.type': 1 },
    { name: 'idx_ana_paid_type' }
);

/* Optional cleanup in the D4 test database:
db.patient_case_files.dropIndex('idx_ana_symptom_name');
db.patient_case_files.dropIndex('idx_ana_consultation_type');
db.participant_training_profiles.dropIndex('idx_ana_purchase_paid');
db.participant_training_profiles.dropIndex('idx_ana_recording_from');
db.participant_training_profiles.dropIndex('idx_ana_paid_program');
db.participant_training_profiles.dropIndex('idx_ana_paid_type');
*/
