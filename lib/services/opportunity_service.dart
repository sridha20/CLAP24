import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/opportunity_model.dart';

class OpportunityService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _opportunities =>
      _firestore.collection('opportunities');

  // Create a new opportunity.
  Future<String> createOpportunity(OpportunityModel opportunity) async {
    final document = _opportunities.doc();

    final newOpportunity = OpportunityModel(
      id: document.id,
      createdBy: opportunity.createdBy,
      title: opportunity.title,
      description: opportunity.description,
      opportunityType: opportunity.opportunityType,
      rolesRequired: opportunity.rolesRequired,
      location: opportunity.location,
      isRemote: opportunity.isRemote,
      compensation: opportunity.compensation,
      applicationDeadline: opportunity.applicationDeadline,
      createdAt: opportunity.createdAt,
      updatedAt: opportunity.updatedAt,
      status: opportunity.status,
      imageUrl: opportunity.imageUrl,

      // Additional opportunity details.
      directorName: opportunity.directorName,
      productionName: opportunity.productionName,
      projectStartDate: opportunity.projectStartDate,
      projectEndDate: opportunity.projectEndDate,
      experienceRequirement: opportunity.experienceRequirement,
      ageLimit: opportunity.ageLimit,
      genderRequirement: opportunity.genderRequirement,
      additionalInformation: opportunity.additionalInformation,
      galleryImageUrls: opportunity.galleryImageUrls,
    );

    await document.set(newOpportunity.toMap());

    return document.id;
  }

  // Get all open opportunities.
  Stream<List<OpportunityModel>> getOpenOpportunities() {
    return _opportunities
        .where('status', isEqualTo: 'open')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) => OpportunityModel.fromMap(document.data()))
          .toList();
    });
  }

  // Get opportunities posted by a particular user.
  Stream<List<OpportunityModel>> getMyOpportunities(String uid) {
    return _opportunities
        .where('createdBy', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) => OpportunityModel.fromMap(document.data()))
          .toList();
    });
  }

  // Get one opportunity by its document ID.
  Future<OpportunityModel?> getOpportunityById(String id) async {
    final document = await _opportunities.doc(id).get();

    if (!document.exists || document.data() == null) {
      return null;
    }

    return OpportunityModel.fromMap(document.data()!);
  }

  // Update an existing opportunity.
  Future<void> updateOpportunity({
    required String id,
    required String title,
    required String description,
    required String opportunityType,
    required List<String> rolesRequired,
    required String location,
    required bool isRemote,
    required String compensation,
    required DateTime? applicationDeadline,
    String imageUrl = '',

    // Additional opportunity details.
    String directorName = '',
    String productionName = '',
    DateTime? projectStartDate,
    DateTime? projectEndDate,
    String experienceRequirement = '',
    String ageLimit = '',
    String genderRequirement = '',
    String additionalInformation = '',
    List<String> galleryImageUrls = const [],
  }) async {
    await _opportunities.doc(id).update({
      'title': title,
      'description': description,
      'opportunityType': opportunityType,
      'rolesRequired': rolesRequired,
      'location': location,
      'isRemote': isRemote,
      'compensation': compensation,
      'applicationDeadline': applicationDeadline != null
          ? Timestamp.fromDate(applicationDeadline)
          : null,
      'imageUrl': imageUrl,

      // Additional opportunity details.
      'directorName': directorName,
      'productionName': productionName,
      'projectStartDate': projectStartDate != null
          ? Timestamp.fromDate(projectStartDate)
          : null,
      'projectEndDate': projectEndDate != null
          ? Timestamp.fromDate(projectEndDate)
          : null,
      'experienceRequirement': experienceRequirement,
      'ageLimit': ageLimit,
      'genderRequirement': genderRequirement,
      'additionalInformation': additionalInformation,
      'galleryImageUrls': galleryImageUrls,

      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Close an opportunity without deleting it.
  Future<void> closeOpportunity(String id) async {
    await _opportunities.doc(id).update({
      'status': 'closed',
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
