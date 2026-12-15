
import 'package:cloud_firestore/cloud_firestore.dart';

class OpportunityModel {
  final String id;
  final String createdBy;
  final String title;
  final String description;
  final String opportunityType;
  final List<String> rolesRequired;
  final String location;
  final bool isRemote;
  final String compensation;
  final DateTime? applicationDeadline;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String status;
  final String imageUrl;

  // Additional opportunity details
  final String directorName;
  final String productionName;
  final DateTime? projectStartDate;
  final DateTime? projectEndDate;
  final String experienceRequirement;
  final String ageLimit;
  final String genderRequirement;
  final String additionalInformation;

  // imageUrl remains the main cover image.
  // galleryImageUrls stores additional photos.
  final List<String> galleryImageUrls;

  OpportunityModel({
    required this.id,
    required this.createdBy,
    required this.title,
    required this.description,
    required this.opportunityType,
    this.rolesRequired = const [],
    this.location = '',
    this.isRemote = false,
    this.compensation = '',
    this.applicationDeadline,
    required this.createdAt,
    required this.updatedAt,
    this.status = 'open',
    this.imageUrl = '',
    this.directorName = '',
    this.productionName = '',
    this.projectStartDate,
    this.projectEndDate,
    this.experienceRequirement = '',
    this.ageLimit = '',
    this.genderRequirement = '',
    this.additionalInformation = '',
    this.galleryImageUrls = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'createdBy': createdBy,
      'title': title,
      'description': description,
      'opportunityType': opportunityType,
      'rolesRequired': rolesRequired,
      'location': location,
      'isRemote': isRemote,
      'compensation': compensation,
      'applicationDeadline': applicationDeadline != null
          ? Timestamp.fromDate(applicationDeadline!)
          : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'status': status,
      'imageUrl': imageUrl,

      // Additional details
      'directorName': directorName,
      'productionName': productionName,
      'projectStartDate': projectStartDate != null
          ? Timestamp.fromDate(projectStartDate!)
          : null,
      'projectEndDate': projectEndDate != null
          ? Timestamp.fromDate(projectEndDate!)
          : null,
      'experienceRequirement': experienceRequirement,
      'ageLimit': ageLimit,
      'genderRequirement': genderRequirement,
      'additionalInformation': additionalInformation,
      'galleryImageUrls': galleryImageUrls,
    };
  }

  factory OpportunityModel.fromMap(Map<String, dynamic> map) {
    DateTime? readDate(dynamic value) {
      if (value is Timestamp) {
        return value.toDate();
      }
      if (value is DateTime) {
        return value;
      }
      return null;
    }

    return OpportunityModel(
      id: map['id'] ?? '',
      createdBy: map['createdBy'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      opportunityType: map['opportunityType'] ?? '',
      rolesRequired: List<String>.from(map['rolesRequired'] ?? []),
      location: map['location'] ?? '',
      isRemote: map['isRemote'] ?? false,
      compensation: map['compensation'] ?? '',
      applicationDeadline: readDate(map['applicationDeadline']),
      createdAt: readDate(map['createdAt']) ?? DateTime.now(),
      updatedAt: readDate(map['updatedAt']) ?? DateTime.now(),
      status: map['status'] ?? 'open',
      imageUrl: map['imageUrl'] ?? '',

      // Additional details
      directorName: map['directorName'] ?? '',
      productionName: map['productionName'] ?? '',
      projectStartDate: readDate(map['projectStartDate']),
      projectEndDate: readDate(map['projectEndDate']),
      experienceRequirement: map['experienceRequirement'] ?? '',
      ageLimit: map['ageLimit'] ?? '',
      genderRequirement: map['genderRequirement'] ?? '',
      additionalInformation: map['additionalInformation'] ?? '',
      galleryImageUrls: List<String>.from(
        map['galleryImageUrls'] ?? [],
      ),
    );
  }
}
