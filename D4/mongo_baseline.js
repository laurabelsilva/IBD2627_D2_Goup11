/*
 * Salus D4 - MongoDB baseline (Before_Optimization) of the 10 queries of D3
 *
 * The 10 pipelines below are the ones of 03_crud_and_queries.js (D3), unchanged,
 * with ONE difference: Q6 uses the fixed date 2024-02-01 instead of "today"
 * (the same date as the SQL version), so the result does not change from day to day.
 *
 * How to run (Git Bash or PowerShell, in the folder where you saved this file):
 *   mongosh "mongodb://127.0.0.1:27017/salus_d4" --file mongo_baseline.js
 *
 * What it does for each query:
 *   - runs it 6 times; the 1st run (cold cache) is discarded, the next 5 are reported
 *   - for every run it takes the server time of explain("executionStats")
 *     and also the wall-clock time of the real execution (cross-check)
 *   - writes the last explain to Qn_Before_Optimization_MongoDB.txt (evidence for the report)
 *
 * It only READS data. It does not change anything in the database.
 */

const salus = db;
const today = "2024-02-01";          // fixed reference date (same as the SQL Q6)
const RUNS = 6;                      // 1 discarded + 5 used

const q2Patient = salus.patient_case_files.findOne(
    { "consultations.0": { $exists: true } },
    { _id: 1 }
);
const q2PatientId = q2Patient ? q2Patient._id : null;

const queries = [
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

// ---------------------------------------------------------------------------
// Helpers: read the numbers from the explain document as text, so it works
// whatever the explain layout of the server version is.
// ---------------------------------------------------------------------------
function numbersOf(text, key) {
    const re = new RegExp('"' + key + '":(?:\\{"\\$numberLong":")?(\\d+)', "g");
    const out = [];
    let m;
    while ((m = re.exec(text)) !== null) out.push(Number(m[1]));
    return out;
}

function summarize(explainDoc) {
    const text = JSON.stringify(explainDoc);
    const times = numbersOf(text, "executionTimeMillis").concat(numbersOf(text, "executionTimeMillisEstimate"));
    const docs = numbersOf(text, "totalDocsExamined");
    const keys = numbersOf(text, "totalKeysExamined");
    let scan = "?";
    if (text.indexOf("COLLSCAN") >= 0) scan = "COLLSCAN";
    else if (text.indexOf("IXSCAN") >= 0) scan = "IXSCAN";
    else if (text.indexOf("IDHACK") >= 0) scan = "IDHACK";
    return {
        serverMs: times.length ? Math.max.apply(null, times) : null,
        docs: docs.length ? docs[0] : null,
        keys: keys.length ? keys[0] : null,
        scan: scan
    };
}

function average(values) {
    return values.reduce(function (a, b) { return a + b; }, 0) / values.length;
}

// ---------------------------------------------------------------------------
// Run
// ---------------------------------------------------------------------------
print("Salus D4 - MongoDB baseline | database: " + db.getName() +
      " | Q6 reference date: " + today + " | Q2 patient _id: " + q2PatientId);
if (q2PatientId === null) {
    print("WARNING: no patient with consultations found. Check that the migration ran in this database.");
}

const results = [];
queries.forEach(function (q) {
    const coll = salus.getCollection(q.coll);
    const serverRuns = [];
    const wallRuns = [];
    let rows = 0;
    let last = null;
    let lastExplain = null;

    for (let i = 0; i < RUNS; i++) {
        const t0 = Date.now();
        rows = coll.aggregate(q.pipeline).toArray().length;
        const wall = Date.now() - t0;
        lastExplain = coll.explain("executionStats").aggregate(q.pipeline);
        last = summarize(lastExplain);
        if (i > 0) {                      // run 0 = cold cache, discarded
            serverRuns.push(last.serverMs === null ? NaN : last.serverMs);
            wallRuns.push(wall);
        }
    }

    try {
        require("fs").writeFileSync(q.id + "_Before_Optimization_MongoDB.txt",
                                    JSON.stringify(lastExplain, null, 2));
    } catch (e) {
        print("  (could not write the explain file for " + q.id + ": " + e.message + ")");
    }

    results.push({ id: q.id, serverRuns: serverRuns, wallRuns: wallRuns, rows: rows, last: last });
    print(q.id + " done: " + rows + " row(s), " + last.scan + ", docs examined " + last.docs);
});

print("\n==================== COPY TO THE EXCEL (sheet Medicoes, MongoDB rows) ====================");
print("run1..run5 = server time of explain('executionStats') in ms (columns D to H)");
print("planning_time_ms = N/A | cost_or_docs_examined = '<n> docs' | scan_type = COLLSCAN / IXSCAN\n");
results.forEach(function (r) {
    print(r.id);
    print("  D:H   " + r.serverRuns.join("\t") + "     (average " + average(r.serverRuns).toFixed(1) + " ms)");
    print("  J:L   N/A\t" + r.last.docs + " docs\t" + r.last.scan);
    print("  check rows returned: " + r.rows + " | wall-clock runs (ms): " + r.wallRuns.join(", ") +
          " (average " + average(r.wallRuns).toFixed(1) + ")");
});
print("\nExpected rows returned (same as SQL): Q1=10 Q2=2 Q3=10 Q4=10 Q5=10 Q6=10 Q7=2 Q8=2 Q9=2 Q10=10");
