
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
  });

  // Convert opportunity information into Firestore data.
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
    };
  }

  // Create an opportunity from Firestore data.
  factory OpportunityModel.fromMap(
    Map<String, dynamic> map,
  ) {
    return OpportunityModel(
      id: map['id'] ?? '',
      createdBy: map['createdBy'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      opportunityType: map['opportunityType'] ?? '',
      rolesRequired: List<String>.from(
        map['rolesRequired'] ?? [],
      ),
      location: map['location'] ?? '',
      isRemote: map['isRemote'] ?? false,
      compensation: map['compensation'] ?? '',
      applicationDeadline:
          map['applicationDeadline'] is Timestamp
              ? (map['applicationDeadline'] as Timestamp).toDate()
              : null,
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: map['updatedAt'] is Timestamp
          ? (map['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
      status: map['status'] ?? 'open',
    );
  }
}
