/*
 * Candidate MongoDB rewrites for five selected Salus queries.
 * The same Q6 date is used in the SQL and MongoDB baselines.
 *
 * @author Ana Paula Tavares 68081
 * @author Laura Silva 68469
 * @author Xiaoji Wu 59800
 */

const d4Today = '2024-02-01';

const d4Rewrites = [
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

// The benchmark runner sets D4_DEFINE_ONLY to inspect these pipelines.
if (typeof D4_DEFINE_ONLY === 'undefined' || !D4_DEFINE_ONLY) {
    d4Rewrites.forEach(function (query) {
        print('\n' + query.id + ' — rewritten query');
        db.getCollection(query.collection).aggregate(query.pipeline).forEach(printjson);
    });
}
