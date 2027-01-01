import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _publicProfiles =>
      _firestore.collection('publicProfiles');

  // Create only missing private and public profile documents.
  // Existing documents are never overwritten.
  Future<void> createUserProfile(UserModel user) async {
    final privateRef = _users.doc(user.uid);
    final publicRef = _publicProfiles.doc(user.uid);

    await _firestore.runTransaction((transaction) async {
      final privateDocument = await transaction.get(privateRef);
      final publicDocument = await transaction.get(publicRef);

      if (!privateDocument.exists) {
        transaction.set(privateRef, user.toPrivateMap());
      }

      if (!publicDocument.exists) {
        transaction.set(publicRef, user.toPublicMap());
      }
    });
  }

  // Retrieve the signed-in user's private account and professional profile.
  Future<UserModel?> getUserProfile(String uid) async {
    final results = await Future.wait([
      _users.doc(uid).get(),
      _publicProfiles.doc(uid).get(),
    ]);

    final privateData = results[0].data();
    final publicData = results[1].data();
    if (privateData == null || publicData == null) return null;

    return UserModel.fromMaps(
      uid: uid,
      privateData: privateData,
      publicData: publicData,
    );
  }

  // Save onboarding or edited professional details.
  // Deliberately does not modify visibility/publishedAt: editing a published
  // profile must not silently unpublish it. New profiles start private in
  // createUserProfile().
  Future<void> updateUserProfile({
    required String uid,
    required String fullName,
    required String phoneNumber,
    required String bio,
    required List<String> creativeRoles,
    required List<String> lookingFor,
    required List<String> skills,
    required String portfolioUrl,
    required String profileImageUrl,
    int? age,
    String country = '',
    String region = '',
    String city = '',
    String primaryRole = '',
    String experienceLevel = '',
    String availability = '',
    List<String> preferredProjectTypes = const [],
    List<String> workArrangement = const [],
    List<Map<String, dynamic>> portfolioLinks = const [],
    List<Map<String, dynamic>> featuredProjects = const [],
    bool onboardingCompleted = true,
    int onboardingStep = 4,
  }) async {
    final batch = _firestore.batch();

    batch.set(
      _users.doc(uid),
      {
        'phoneNumber': phoneNumber,
        'age': age,
        'onboardingCompleted': onboardingCompleted,
        'onboardingStep': onboardingStep,
      },
      SetOptions(merge: true),
    );

    batch.set(
      _publicProfiles.doc(uid),
      {
        'uid': uid,
        'fullName': fullName,
        'bio': bio,
        'creativeRoles': creativeRoles,
        'lookingFor': lookingFor,
        'skills': skills,
        'portfolioUrl': portfolioUrl,
        'profileImageUrl': profileImageUrl,
        'country': country,
        'region': region,
        'city': city,
        'primaryRole': primaryRole,
        'experienceLevel': experienceLevel,
        'availability': availability,
        'preferredProjectTypes': preferredProjectTypes,
        'workArrangement': workArrangement,
        'portfolioLinks': portfolioLinks,
        'featuredProjects': featuredProjects,
      },
      SetOptions(merge: true),
    );

    await batch.commit();
  }

  // Publishing is a separate, explicit user action.
  Future<void> publishProfile(String uid) async {
    await _publicProfiles.doc(uid).update({
      'visibility': 'public',
      'publishedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> unpublishProfile(String uid) async {
    await _publicProfiles.doc(uid).update({
      'visibility': 'private',
      'publishedAt': null,
    });
  }
}
