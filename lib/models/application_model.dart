
import 'package:cloud_firestore/cloud_firestore.dart';

class ApplicationModel {
  final String id;
  final String opportunityId;
  final String applicantId;
  final String creatorId;
  final String applicantName;
  final String applicantProfileImage;
  final String message;
  final String portfolioUrl;
  final String status;
  final DateTime appliedAt;
  final DateTime updatedAt;

  ApplicationModel({
    required this.id,
    required this.opportunityId,
    required this.applicantId,
    required this.creatorId,
    required this.applicantName,
    this.applicantProfileImage = '',
    this.message = '',
    this.portfolioUrl = '',
    this.status = 'pending',
    required this.appliedAt,
    required this.updatedAt,
  });

  // Convert application information into Firestore data.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'opportunityId': opportunityId,
      'applicantId': applicantId,
      'creatorId': creatorId,
      'applicantName': applicantName,
      'applicantProfileImage': applicantProfileImage,
      'message': message,
      'portfolioUrl': portfolioUrl,
      'status': status,
      'appliedAt': Timestamp.fromDate(appliedAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  // Create an application from Firestore data.
  factory ApplicationModel.fromMap(
    Map<String, dynamic> map,
  ) {
    return ApplicationModel(
      id: map['id'] ?? '',
      opportunityId: map['opportunityId'] ?? '',
      applicantId: map['applicantId'] ?? '',
      creatorId: map['creatorId'] ?? '',
      applicantName: map['applicantName'] ?? '',
      applicantProfileImage:
          map['applicantProfileImage'] ?? '',
      message: map['message'] ?? '',
      portfolioUrl: map['portfolioUrl'] ?? '',
      status: map['status'] ?? 'pending',
      appliedAt: map['appliedAt'] is Timestamp
          ? (map['appliedAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: map['updatedAt'] is Timestamp
          ? (map['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }
}
