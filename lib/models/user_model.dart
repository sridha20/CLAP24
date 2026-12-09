import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  // Account identity
  final String uid;
  final String email;
  final String phoneNumber;
  final DateTime createdAt;

  // Professional identity
  final String fullName;
  final String bio;
  final String profileImageUrl;
  final String country;
  final String region;
  final String city;

  // Private personal information
  final int? age;

  // Creative identity
  final String primaryRole;
  final List<String> creativeRoles;
  final List<String> skills;
  final String experienceLevel;

  // Aspirations
  final List<String> lookingFor;
  final String availability;
  final List<String> preferredProjectTypes;
  final List<String> workArrangement;

  // Portfolio
  final String portfolioUrl;
  final List<Map<String, dynamic>> portfolioLinks;
  final List<Map<String, dynamic>> featuredProjects;

  // Onboarding and publishing
  final bool onboardingCompleted;
  final int onboardingStep;
  final String visibility;
  final DateTime? publishedAt;

  UserModel({
    required this.uid,
    required this.email,
    this.phoneNumber = '',
    required this.createdAt,
    required this.fullName,
    this.bio = '',
    this.profileImageUrl = '',
    this.country = '',
    this.region = '',
    this.city = '',
    this.age,
    this.primaryRole = '',
    this.creativeRoles = const [],
    this.skills = const [],
    this.experienceLevel = '',
    this.lookingFor = const [],
    this.availability = '',
    this.preferredProjectTypes = const [],
    this.workArrangement = const [],
    this.portfolioUrl = '',
    this.portfolioLinks = const [],
    this.featuredProjects = const [],
    this.onboardingCompleted = false,
    this.onboardingStep = 1,
    this.visibility = 'private',
    this.publishedAt,
  });

  // Backward compatibility with the existing authentication gate.
  bool get profileCompleted => onboardingCompleted;

  // Private account data.
  // Never expose these fields through publicProfiles.
  Map<String, dynamic> toPrivateMap() {
    return {
      'uid': uid,
      'email': email,
      'phoneNumber': phoneNumber,
      'createdAt': Timestamp.fromDate(createdAt),
      'age': age,
      'onboardingCompleted': onboardingCompleted,
      'onboardingStep': onboardingStep,
    };
  }

  // Professional profile data.
  Map<String, dynamic> toPublicMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'bio': bio,
      'profileImageUrl': profileImageUrl,
      'country': country,
      'region': region,
      'city': city,
      'primaryRole': primaryRole,
      'creativeRoles': creativeRoles,
      'skills': skills,
      'experienceLevel': experienceLevel,
      'lookingFor': lookingFor,
      'availability': availability,
      'preferredProjectTypes': preferredProjectTypes,
      'workArrangement': workArrangement,
      'portfolioUrl': portfolioUrl,
      'portfolioLinks': portfolioLinks,
      'featuredProjects': featuredProjects,
      'visibility': visibility,
      'publishedAt': publishedAt == null
          ? null
          : Timestamp.fromDate(publishedAt!),
    };
  }

  factory UserModel.fromMaps({
    required String uid,
    required Map<String, dynamic> privateData,
    required Map<String, dynamic> publicData,
  }) {
    final bool hasOnboardingField = privateData.containsKey(
      'onboardingCompleted',
    );

    // Existing accounts without this field are treated as onboarded.
    final bool completed = hasOnboardingField
        ? privateData['onboardingCompleted'] == true
        : true;

    final publishedTimestamp = publicData['publishedAt'];

    return UserModel(
      uid: uid,
      email: privateData['email'] ?? '',
      phoneNumber: privateData['phoneNumber'] ?? '',
      createdAt: privateData['createdAt'] is Timestamp
          ? (privateData['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      fullName: publicData['fullName'] ?? '',
      bio: publicData['bio'] ?? '',
      profileImageUrl: publicData['profileImageUrl'] ?? '',
      country: publicData['country'] ?? '',
      region: publicData['region'] ?? '',
      city: publicData['city'] ?? '',
      age: privateData['age'] is num
          ? (privateData['age'] as num).toInt()
          : null,
      primaryRole: publicData['primaryRole'] ?? '',
      creativeRoles: List<String>.from(publicData['creativeRoles'] ?? []),
      skills: List<String>.from(publicData['skills'] ?? []),
      experienceLevel: publicData['experienceLevel'] ?? '',
      lookingFor: List<String>.from(publicData['lookingFor'] ?? []),
      availability: publicData['availability'] ?? '',
      preferredProjectTypes: List<String>.from(
        publicData['preferredProjectTypes'] ?? [],
      ),
      workArrangement: List<String>.from(publicData['workArrangement'] ?? []),
      portfolioUrl: publicData['portfolioUrl'] ?? '',
      portfolioLinks:
          (publicData['portfolioLinks'] as List?)
              ?.map((item) => Map<String, dynamic>.from(item))
              .toList() ??
          [],
      featuredProjects:
          (publicData['featuredProjects'] as List?)
              ?.map((item) => Map<String, dynamic>.from(item))
              .toList() ??
          [],
      onboardingCompleted: completed,
      onboardingStep: hasOnboardingField
          ? (privateData['onboardingStep'] as num?)?.toInt() ?? 1
          : 4,
      visibility: publicData['visibility'] ?? 'private',
      publishedAt: publishedTimestamp is Timestamp
          ? publishedTimestamp.toDate()
          : null,
    );
  }
}
