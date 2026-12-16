import 'package:cloud_firestore/cloud_firestore.dart';

class ProjectModel {
  final String id;
  final String title;
  final String description;
  final String category;
  final String projectType;
  final String ownerId;
  final String ownerName;
  final String ownerImageUrl;
  final List<String> collaboratorIds;
  final List<String> mediaUrls;
  final List<String> mediaTypes;
  final String duration;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  const ProjectModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.projectType,
    required this.ownerId,
    required this.ownerName,
    this.ownerImageUrl = '',
    this.collaboratorIds = const [],
    this.mediaUrls = const [],
    this.mediaTypes = const [],
    this.duration = '',
    this.status = 'Ongoing',
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category,
      'projectType': projectType,
      'ownerId': ownerId,
      'ownerName': ownerName,
      'ownerImageUrl': ownerImageUrl,
      'collaboratorIds': collaboratorIds,
      'mediaUrls': mediaUrls,
      'mediaTypes': mediaTypes,
      'duration': duration,
      'status': status,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  factory ProjectModel.fromMap(Map<String, dynamic> map) {
    return ProjectModel(
      id: map['id'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      category: map['category'] ?? '',
      projectType: map['projectType'] ?? '',
      ownerId: map['ownerId'] ?? '',
      ownerName: map['ownerName'] ?? '',
      ownerImageUrl: map['ownerImageUrl'] ?? '',
      collaboratorIds: List<String>.from(map['collaboratorIds'] ?? []),
      mediaUrls: List<String>.from(map['mediaUrls'] ?? []),
      mediaTypes: List<String>.from(map['mediaTypes'] ?? []),
      duration: map['duration'] ?? '',
      status: map['status'] ?? 'Ongoing',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }
}
