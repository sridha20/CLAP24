
import 'package:cloud_firestore/cloud_firestore.dart';

class PostModel {
  final String id;
  final String createdBy;
  final String creatorName;
  final String creatorProfileImage;
  final String content;
  final List<String> imageUrls;
  final String postType;
  final List<String> tags;
  final DateTime createdAt;
  final DateTime updatedAt;
  final int likeCount;
  final int commentCount;

  PostModel({
    required this.id,
    required this.createdBy,
    required this.creatorName,
    this.creatorProfileImage = '',
    required this.content,
    this.imageUrls = const [],
    this.postType = 'general',
    this.tags = const [],
    required this.createdAt,
    required this.updatedAt,
    this.likeCount = 0,
    this.commentCount = 0,
  });

  // Convert post information into Firestore data.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'createdBy': createdBy,
      'creatorName': creatorName,
      'creatorProfileImage': creatorProfileImage,
      'content': content,
      'imageUrls': imageUrls,
      'postType': postType,
      'tags': tags,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
      'likeCount': likeCount,
      'commentCount': commentCount,
    };
  }

  // Create a post from Firestore data.
  factory PostModel.fromMap(Map<String, dynamic> map) {
    return PostModel(
      id: map['id'] ?? '',
      createdBy: map['createdBy'] ?? '',
      creatorName: map['creatorName'] ?? '',
      creatorProfileImage: map['creatorProfileImage'] ?? '',
      content: map['content'] ?? '',
      imageUrls: List<String>.from(map['imageUrls'] ?? []),
      postType: map['postType'] ?? 'general',
      tags: List<String>.from(map['tags'] ?? []),
      createdAt: map['createdAt'] is Timestamp
          ? (map['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      updatedAt: map['updatedAt'] is Timestamp
          ? (map['updatedAt'] as Timestamp).toDate()
          : DateTime.now(),
      likeCount: map['likeCount'] ?? 0,
      commentCount: map['commentCount'] ?? 0,
    );
  }
}
