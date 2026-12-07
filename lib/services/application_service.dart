
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/application_model.dart';

class ApplicationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _applications =>
      _firestore.collection('applications');

  // Submit an application.
  Future<String> submitApplication(
    ApplicationModel application,
  ) async {
    // Prevent the same user from applying twice.
    final existingApplication = await _applications
        .where('opportunityId', isEqualTo: application.opportunityId)
        .where('applicantId', isEqualTo: application.applicantId)
        .limit(1)
        .get();

    if (existingApplication.docs.isNotEmpty) {
      throw Exception('You have already applied to this opportunity.');
    }

    final document = _applications.doc();

    final newApplication = ApplicationModel(
      id: document.id,
      opportunityId: application.opportunityId,
      applicantId: application.applicantId,
      creatorId: application.creatorId,
      applicantName: application.applicantName,
      applicantProfileImage: application.applicantProfileImage,
      message: application.message,
      portfolioUrl: application.portfolioUrl,
      status: 'pending',
      appliedAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    await document.set(newApplication.toMap());

    return document.id;
  }

  // Get applications submitted by a user.
  Stream<List<ApplicationModel>> getMyApplications(String uid) {
    return _applications
        .where('applicantId', isEqualTo: uid)
        .orderBy('appliedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) => ApplicationModel.fromMap(document.data()))
          .toList();
    });
  }

  // Get applications received by an opportunity creator.
  Stream<List<ApplicationModel>> getReceivedApplications(String uid) {
    return _applications
        .where('creatorId', isEqualTo: uid)
        .orderBy('appliedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) => ApplicationModel.fromMap(document.data()))
          .toList();
    });
  }

  // Get applications for one particular opportunity.
  Stream<List<ApplicationModel>> getApplicationsForOpportunity(
    String opportunityId,
  ) {
    return _applications
        .where('opportunityId', isEqualTo: opportunityId)
        .orderBy('appliedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) => ApplicationModel.fromMap(document.data()))
          .toList();
    });
  }

  // Update an application's status.
  Future<void> updateApplicationStatus({
    required String applicationId,
    required String status,
  }) async {
    const allowedStatuses = [
      'pending',
      'shortlisted',
      'accepted',
      'rejected',
    ];

    if (!allowedStatuses.contains(status)) {
      throw ArgumentError('Invalid application status.');
    }

    await _applications.doc(applicationId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Withdraw an application.
  Future<void> withdrawApplication(String applicationId) async {
    await _applications.doc(applicationId).update({
      'status': 'withdrawn',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
