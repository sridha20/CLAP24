
import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;

  // Private account information
  final String email;
  final String phoneNumber;
  final DateTime createdAt;

  // Public professional profile information
  final String fullName;
  final String bio;
  final List<String> creativeRoles;
  final List<String> lookingFor;
  final List<String> skills;
  final String portfolioUrl;
  final String profileImageUrl;

  UserModel({
    required this.uid,
    required this.email,
    this.phoneNumber = '',
    required this.createdAt,
    required this.fullName,
    this.bio = '',
    this.creativeRoles = const [],
    this.lookingFor = const [],
    this.skills = const [],
    this.portfolioUrl = '',
    this.profileImageUrl = '',
  });

  Map<String, dynamic> toPrivateMap() {
    return {
      'uid': uid,
      'email': email,
      'phoneNumber': phoneNumber,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  Map<String, dynamic> toPublicMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'bio': bio,
      'creativeRoles': creativeRoles,
      'lookingFor': lookingFor,
      'skills': skills,
      'portfolioUrl': portfolioUrl,
      'profileImageUrl': profileImageUrl,
    };
  }

  factory UserModel.fromMaps({
    required String uid,
    required Map<String, dynamic> privateData,
    required Map<String, dynamic> publicData,
  }) {
    return UserModel(
      uid: uid,
      email: privateData['email'] ?? '',
      phoneNumber: privateData['phoneNumber'] ?? '',
      createdAt: privateData['createdAt'] is Timestamp
          ? (privateData['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      fullName: publicData['fullName'] ?? '',
      bio: publicData['bio'] ?? '',
      creativeRoles:
          List<String>.from(publicData['creativeRoles'] ?? []),
      lookingFor:
          List<String>.from(publicData['lookingFor'] ?? []),
      skills: List<String>.from(publicData['skills'] ?? []),
      portfolioUrl: publicData['portfolioUrl'] ?? '',
      profileImageUrl: publicData['profileImageUrl'] ?? '',
    );
  }
}


