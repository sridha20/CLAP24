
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

  // Retrieve private account and public profile data.
  Future<UserModel?> getUserProfile(String uid) async {
    final results = await Future.wait([
      _users.doc(uid).get(),
      _publicProfiles.doc(uid).get(),
    ]);

    final privateDocument = results[0];
    final publicDocument = results[1];

    if (!privateDocument.exists || !publicDocument.exists) {
      return null;
    }

    final privateData = privateDocument.data();
    final publicData = publicDocument.data();

    if (privateData == null || publicData == null) {
      return null;
    }

    return UserModel.fromMaps(
      uid: uid,
      privateData: privateData,
      publicData: publicData,
    );
  }

  // Update private and public profile information.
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
  }) async {
    final batch = _firestore.batch();

    batch.update(
      _users.doc(uid),
      {'phoneNumber': phoneNumber},
    );

    batch.update(
      _publicProfiles.doc(uid),
      {
        'fullName': fullName,
        'bio': bio,
        'creativeRoles': creativeRoles,
        'lookingFor': lookingFor,
        'skills': skills,
        'portfolioUrl': portfolioUrl,
        'profileImageUrl': profileImageUrl,
      },
    );

    await batch.commit();
  }
}
