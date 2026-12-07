/*
 * 
 * @author Ana Paula Tavares 68081
 * @author Laura Silva 68469
 * @author Xiaoji Wu 59800
 * 
 * benchmarks.js test MongoDB
 */
const salus = db;
const today = '2024-02-01';
const d4Today = today;
const stage = typeof D4_STAGE === 'undefined' ? 'baseline' : D4_STAGE;
const patients = salus.patient_case_files.find(
  { 'consultations.0': { $exists: true } }, { _id: 1 }
).sort({ _id: 1 }).limit(1).toArray();
const q2PatientId = patients.length ? patients[0]._id : null;
if (q2PatientId === null) throw new Error('No patient with consultations found.');

const baselineQueries = [
    { id: "Q1", coll: "patient_case_files", pipeline: [
        { $unwind: "$consultations" },
        { $unwind: "$consultations.symptoms" },
        { $match: { "consultations.symptoms.name": "Headache" } },
        { $group: {
            _id: "$patient.patientId",
            patient: { $first: "$patient.name" },
            headacheConsultations: { $sum: 1 },
            latestConsultation: { $max: "$consultations.date" }
        } },
        { $sort: { headacheConsultations: -1, patient: 1 } },
        { $limit: 10 }
    ] },

    { id: "Q2", coll: "patient_case_files", pipeline: [
        { $match: { _id: q2PatientId } },
        { $unwind: "$consultations" },
        { $addFields: {
            symptomCount: { $size: { $ifNull: ["$consultations.symptoms", []] } },
            homeopathIsAssigned: { $in: [
                "$consultations.homeopath.homeopathId",
                "$assignedHomeopaths.homeopathId"
            ] }
        } },
        { $project: {
            _id: 0,
            patientId: "$patient.patientId",
            patient: "$patient.name",
            date: "$consultations.date",
            type: "$consultations.type",
            homeopath: "$consultations.homeopath.name",
            homeopathIsAssigned: 1,
            decision: "$consultations.prescription.decision",
            medication: "$consultations.prescription.medication.name",
            symptomCount: 1,
            symptoms: "$consultations.symptoms.name"
        } },
        { $sort: { date: 1, type: 1 } }
    ] },

    { id: "Q3", coll: "patient_case_files", pipeline: [
        { $unwind: "$assignedHomeopaths" },
        { $group: {
            _id: "$assignedHomeopaths.homeopathId",
            homeopath: { $first: "$assignedHomeopaths.name" },
            totalPatients: { $sum: 1 }
        } },
        { $sort: { totalPatients: -1, homeopath: 1 } },
        { $limit: 10 }
    ] },

    { id: "Q4", coll: "patient_case_files", pipeline: [
        { $unwind: "$consultations" },
        { $match: { "consultations.prescription.decision": "MEDICATE" } },
        { $group: {
            _id: "$consultations.prescription.medication.name",
            prescriptions: { $sum: 1 },
            patients: { $addToSet: "$patient.patientId" }
        } },
        { $project: {
            _id: 0,
            medication: "$_id",
            prescriptions: 1,
            distinctPatients: { $size: "$patients" }
        } },
        { $sort: { prescriptions: -1, medication: 1 } }
    ] },

    { id: "Q5", coll: "patient_case_files", pipeline: [
        { $unwind: "$consultations" },
        { $group: {
            _id: "$patient.patientId",
            patient: { $first: "$patient.name" },
            totalConsultations: { $sum: 1 },
            initialVisits: { $sum: { $cond: [{ $eq: ["$consultations.type", "Initial"] }, 1, 0] } },
            followUpVisits: { $sum: { $cond: [{ $eq: ["$consultations.type", "Follow-up"] }, 1, 0] } },
            firstConsultation: { $min: "$consultations.date" },
            latestConsultation: { $max: "$consultations.date" },
            decisions: { $addToSet: "$consultations.prescription.decision" }
        } },
        { $match: { totalConsultations: { $gt: 1 } } },
        { $project: {
            _id: 0,
            patientId: "$_id",
            patient: 1,
            totalConsultations: 1,
            initialVisits: 1,
            followUpVisits: 1,
            firstConsultation: 1,
            latestConsultation: 1,
            decisions: 1
        } },
        { $sort: { followUpVisits: -1, latestConsultation: -1, patient: 1 } },
        { $limit: 10 }
    ] },

    { id: "Q6", coll: "participant_training_profiles", pipeline: [
        { $unwind: "$purchases" },
        { $match: { "purchases.paid": true } },
        { $unwind: "$purchases.accessibleSessions" },
        { $match: {
            "purchases.accessibleSessions.recording": { $ne: null },
            "purchases.accessibleSessions.recording.availableFrom": { $lte: today },
            "purchases.accessibleSessions.recording.availableUntil": { $gte: today }
        } },
        { $group: {
            _id: {
                participantId: "$participant.participantId",
                sessionId: "$purchases.accessibleSessions.sessionId"
            },
            participant: { $first: "$participant.name" },
            session: { $first: "$purchases.accessibleSessions.topic" },
            sessionDate: { $first: "$purchases.accessibleSessions.sessionDate" },
            recordingUrl: { $first: "$purchases.accessibleSessions.recording.url" },
            availableUntil: { $max: "$purchases.accessibleSessions.recording.availableUntil" }
        } },
        { $project: {
            _id: 0,
            participant: 1,
            session: 1,
            sessionDate: 1,
            recordingUrl: 1,
            availableUntil: 1
        } },
        { $sort: { participant: 1, sessionDate: 1 } },
        { $limit: 10 }
    ] },

    { id: "Q7", coll: "participant_training_profiles", pipeline: [
        { $unwind: "$purchases" },
        { $match: { "purchases.paid": true } },
        { $group: {
            _id: "$purchases.program.programId",
            trainingProgram: { $first: "$purchases.program.name" },
            totalRevenue: { $sum: "$purchases.amount" },
            paidPurchases: { $sum: 1 }
        } },
        { $sort: { totalRevenue: -1 } }
    ] },

    { id: "Q8", coll: "participant_training_profiles", pipeline: [
        { $unwind: "$purchases" },
        { $match: { "purchases.paid": false, "purchases.type": "package" } },
        { $group: {
            _id: "$purchases.program.programId",
            programme: { $first: "$purchases.program.name" },
            pendingPurchases: { $sum: 1 },
            outstandingAmount: { $sum: "$purchases.amount" },
            oldestPurchaseDate: { $min: "$purchases.purchaseDate" },
            participantIds: { $addToSet: "$participant.participantId" },
            examples: { $push: {
                purchaseId: "$purchases.purchaseId",
                participant: "$participant.name",
                amount: "$purchases.amount"
            } }
        } },
        { $project: {
            _id: 0,
            programId: "$_id",
            programme: 1,
            pendingPurchases: 1,
            outstandingAmount: 1,
            oldestPurchaseDate: 1,
            distinctParticipants: { $size: "$participantIds" },
            examplePurchases: { $slice: ["$examples", 5] }
        } },
        { $sort: { outstandingAmount: -1, programme: 1 } }
    ] },

    { id: "Q9", coll: "participant_training_profiles", pipeline: [
        { $unwind: "$certificates" },
        { $project: {
            _id: 0,
            participantId: "$participant.participantId",
            participant: "$participant.name",
            certificateId: "$certificates.certificateId",
            programmeId: "$certificates.program.programId",
            programme: "$certificates.program.name",
            coveredSessions: { $size: "$certificates.coveredSessions" },
            creditedHours: { $multiply: [{ $size: "$certificates.coveredSessions" }, 2] }
        } },
        { $group: {
            _id: { programmeId: "$programmeId", programme: "$programme" },
            certificatesIssued: { $sum: 1 },
            participantIds: { $addToSet: "$participantId" },
            totalCoveredSessions: { $sum: "$coveredSessions" },
            totalCreditedHours: { $sum: "$creditedHours" },
            examples: { $push: {
                participant: "$participant",
                certificateId: "$certificateId",
                creditedHours: "$creditedHours"
            } }
        } },
        { $project: {
            _id: 0,
            programmeId: "$_id.programmeId",
            programme: "$_id.programme",
            certificatesIssued: 1,
            distinctParticipants: { $size: "$participantIds" },
            totalCoveredSessions: 1,
            totalCreditedHours: 1,
            examples: { $slice: ["$examples", 5] }
        } },
        { $sort: { totalCreditedHours: -1, programme: 1 } }
    ] },

    { id: "Q10", coll: "participant_training_profiles", pipeline: [
        { $unwind: "$purchases" },
        { $match: { "purchases.paid": true } },
        { $group: {
            _id: "$participant.participantId",
            participant: { $first: "$participant.name" },
            programmes: { $addToSet: "$purchases.program.name" },
            totalPaidPurchases: { $sum: 1 }
        } },
        { $project: {
            _id: 0,
            participantId: "$_id",
            participant: 1,
            programmes: 1,
            programmeCount: { $size: "$programmes" },
            totalPaidPurchases: 1
        } },
        { $match: { programmeCount: { $gt: 1 } } },
        { $sort: { programmeCount: -1, participant: 1 } },
        { $limit: 10 }
    ] }
];

const rewrittenQueries = [
    { id: 'Q1', collection: 'patient_case_files', pipeline: [
        { $match: { 'consultations.symptoms.name': 'Headache' } },
        { $unwind: '$consultations' },
        { $unwind: '$consultations.symptoms' },
        { $match: { 'consultations.symptoms.name': 'Headache' } },
        { $group: { _id: '$patient.patientId', patient: { $first: '$patient.name' },
            headacheConsultations: { $sum: 1 }, latestConsultation: { $max: '$consultations.date' } } },
        { $sort: { headacheConsultations: -1, patient: 1 } },
        { $limit: 10 }
    ] },
    { id: 'Q5', collection: 'patient_case_files', pipeline: [
        { $match: { 'consultations.1': { $exists: true } } },
        { $unwind: '$consultations' },
        { $group: { _id: '$patient.patientId', patient: { $first: '$patient.name' },
            totalConsultations: { $sum: 1 },
            initialVisits: { $sum: { $cond: [{ $eq: ['$consultations.type', 'Initial'] }, 1, 0] } },
            followUpVisits: { $sum: { $cond: [{ $eq: ['$consultations.type', 'Follow-up'] }, 1, 0] } },
            firstConsultation: { $min: '$consultations.date' }, latestConsultation: { $max: '$consultations.date' },
            decisions: { $addToSet: '$consultations.prescription.decision' } } },
        { $match: { totalConsultations: { $gt: 1 } } },
        { $project: { _id: 0, patientId: '$_id', patient: 1, totalConsultations: 1,
            initialVisits: 1, followUpVisits: 1, firstConsultation: 1, latestConsultation: 1, decisions: 1 } },
        { $sort: { followUpVisits: -1, latestConsultation: -1, patient: 1 } },
        { $limit: 10 }
    ] },
    { id: 'Q6', collection: 'participant_training_profiles', pipeline: [
        // This first filter is broad; the exact session filters remain below
        // after each array is expanded, so different array elements cannot
        // accidentally be combined in the final result.
        { $match: {
            'purchases.paid': true,
            'purchases.accessibleSessions.recording.availableFrom': { $lte: d4Today },
            'purchases.accessibleSessions.recording.availableUntil': { $gte: d4Today }
        } },
        { $unwind: '$purchases' },
        { $match: { 'purchases.paid': true } },
        { $unwind: '$purchases.accessibleSessions' },
        { $match: { 'purchases.accessibleSessions.recording': { $ne: null },
            'purchases.accessibleSessions.recording.availableFrom': { $lte: d4Today },
            'purchases.accessibleSessions.recording.availableUntil': { $gte: d4Today } } },
        { $group: { _id: { participantId: '$participant.participantId', sessionId: '$purchases.accessibleSessions.sessionId' },
            participant: { $first: '$participant.name' }, session: { $first: '$purchases.accessibleSessions.topic' },
            sessionDate: { $first: '$purchases.accessibleSessions.sessionDate' },
            recordingUrl: { $first: '$purchases.accessibleSessions.recording.url' },
            availableUntil: { $max: '$purchases.accessibleSessions.recording.availableUntil' } } },
        { $project: { _id: 0, participant: 1, session: 1, sessionDate: 1, recordingUrl: 1, availableUntil: 1 } },
        { $sort: { participant: 1, sessionDate: 1 } },
        { $limit: 10 }
    ] },
        { id: 'Q7', collection: 'participant_training_profiles', pipeline: [
        { $project: {
            paidPurchases: {
                $filter: {
                    input: { $ifNull: ['$purchases', []] },
                    as: 'p',
                    cond: { $eq: ['$$p.paid', true] }
                }
            }
        } },
        { $unwind: '$paidPurchases' },
        { $group: {
            _id: '$paidPurchases.program.programId',
            trainingProgram: { $first: '$paidPurchases.program.name' },
            totalRevenue: { $sum: '$paidPurchases.amount' },
            paidPurchases: { $sum: 1 }
        } },
        { $sort: { totalRevenue: -1 } }
    ] },
       { id: 'Q10', collection: 'participant_training_profiles', pipeline: [
        { $project: {
            _id: 0,
            participantId: '$participant.participantId',
            participant: '$participant.name',
            paid: { $filter: {
                input: { $ifNull: ['$purchases', []] },
                as: 'p',
                cond: { $eq: ['$$p.paid', true] }
            } }
        } },
        { $project: {
            participantId: 1,
            participant: 1,
            totalPaidPurchases: { $size: '$paid' },
            programmes: { $setUnion: [
                { $map: { input: '$paid', as: 'p', in: '$$p.program.name' } },
                []
            ] }
        } },
        { $addFields: { programmeCount: { $size: '$programmes' } } },
        { $match: { programmeCount: { $gt: 1 } } },
        { $sort: { programmeCount: -1, participant: 1 } },
        { $limit: 10 }
    ] }
];

// Avoid changing indexes automatically. Stop if the database is not in the
// required state for the chosen stage.
const expected = {
  patient_case_files: ['idx_ana_symptom_name', 'idx_ana_consultation_type'],
  participant_training_profiles: ['idx_ana_purchase_paid', 'idx_ana_recording_from', 'idx_ana_paid_program', 'idx_ana_paid_type']
};
if (!['baseline','rewriting','index_only','full'].includes(stage)) {
  throw new Error('Use baseline, rewriting, index_only, or full.');
}
const indexedStage = stage === 'index_only' || stage === 'full';
for (const name of Object.keys(expected)) {
  const actual = salus.getCollection(name).getIndexes().map(index => index.name)
    .filter(name => name !== '_id_').sort();
  const wanted = indexedStage ? expected[name].slice().sort() : [];
  if (JSON.stringify(actual) !== JSON.stringify(wanted)) {
    throw new Error('Unexpected indexes for ' + name + ': ' + actual.join(', ') +
      '. See the D4 README and use a dedicated test database.');
  }
}

function scanType(plan) {
  // Read only the winning plan, not the alternatives the optimizer rejected.
  const text = JSON.stringify(plan || {});
  if (text.includes('COLLSCAN')) return 'COLLSCAN';
  if (text.includes('IXSCAN')) return text.includes('FETCH') ? 'FETCH + IXSCAN' : 'IXSCAN';
  if (text.includes('IDHACK')) return 'IDHACK';
  return 'OTHER';
}
function measure(query, stageLabel) {
  const coll = salus.getCollection(query.coll || query.collection);
  const runs = [];
  let explain, cursor, stats;
  for (let run=0; run<6; run++) {
    explain = coll.explain('executionStats').aggregate(query.pipeline);
    cursor = explain;
    if (explain.stages) {
      const cursorStage = explain.stages.find(item => item.$cursor);
      if (cursorStage) cursor = cursorStage.$cursor;
    }
    stats = cursor.executionStats || explain.executionStats;
    if (!stats || stats.executionTimeMillis === undefined) throw new Error('Missing execution statistics for ' + query.id);
    if (run > 0) runs.push(Number(stats.executionTimeMillis));
  }
  const scan = scanType(cursor.queryPlanner ? cursor.queryPlanner.winningPlan : stats.executionStages);
  const mean = runs.reduce((a,b) => a+b, 0) / runs.length;
  const summary = { query_id: query.id, stage: stageLabel, runs_ms: runs,
    execution_time_ms: mean, docs_examined: Number(stats.totalDocsExamined),
    keys_examined: Number(stats.totalKeysExamined), scan_type: scan };
  printjson(summary);
  print('D4_CSV,' + [query.id, 'MongoDB', stageLabel, mean, 'N/A',
    summary.docs_examined, summary.scan_type, 'calculate_from_baseline'].join(','));
  if (typeof D4_VERBOSE !== 'undefined' && D4_VERBOSE) printjson(explain);
}
const selected = ['Q1','Q5','Q6','Q7','Q10'];
if (stage === 'baseline') baselineQueries.forEach(q => measure(q, 'Before_Optimization'));
if (stage === 'rewriting') rewrittenQueries.forEach(q => measure(q, 'After_Rewriting_Only'));
if (stage === 'index_only') baselineQueries.filter(q => selected.includes(q.id)).forEach(q => measure(q, 'After_Index_Only'));
if (stage === 'full') rewrittenQueries.forEach(q => measure(q, 'After_Full_Optimization'));
