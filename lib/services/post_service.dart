
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/post_model.dart';

class PostService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _posts =>
      _firestore.collection('posts');

  // Publish a new post.
  Future<String> createPost(PostModel post) async {
    final document = _posts.doc();

    final newPost = PostModel(
      id: document.id,
      createdBy: post.createdBy,
      creatorName: post.creatorName,
      creatorProfileImage: post.creatorProfileImage,
      content: post.content,
      imageUrls: post.imageUrls,
      postType: post.postType,
      tags: post.tags,
      createdAt: post.createdAt,
      updatedAt: post.updatedAt,
      likeCount: 0,
      commentCount: 0,
    );

    await document.set(newPost.toMap());

    return document.id;
  }

  // Get the posts feed, newest first.
  Stream<List<PostModel>> getPostsFeed() {
    return _posts
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) => PostModel.fromMap(document.data()))
          .toList();
    });
  }

  // Get posts created by a particular user.
  Stream<List<PostModel>> getUserPosts(String uid) {
    return _posts
        .where('createdBy', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((document) => PostModel.fromMap(document.data()))
          .toList();
    });
  }

  // Get one post by its ID.
  Future<PostModel?> getPostById(String postId) async {
    final document = await _posts.doc(postId).get();

    if (!document.exists || document.data() == null) {
      return null;
    }

    return PostModel.fromMap(document.data()!);
  }

  // Edit a post.
  Future<void> updatePost({
    required String postId,
    required String content,
    required List<String> imageUrls,
    required String postType,
    required List<String> tags,
  }) async {
    await _posts.doc(postId).update({
      'content': content,
      'imageUrls': imageUrls,
      'postType': postType,
      'tags': tags,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  // Delete a post.
  Future<void> deletePost(String postId) async {
    await _posts.doc(postId).delete();
  }

  // Like a post. Each user can have only one like document per post.
  Future<void> likePost({
    required String postId,
    required String uid,
  }) async {
    final postReference = _posts.doc(postId);
    final likeReference = postReference.collection('likes').doc(uid);

    await _firestore.runTransaction((transaction) async {
      final likeSnapshot = await transaction.get(likeReference);
      final postSnapshot = await transaction.get(postReference);

      if (!postSnapshot.exists) {
        throw Exception('Post not found.');
      }

      if (likeSnapshot.exists) {
        return;
      }

      transaction.set(likeReference, {
        'userId': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

      transaction.update(postReference, {
        'likeCount': FieldValue.increment(1),
      });
    });
  }

  // Unlike a post.
  Future<void> unlikePost({
    required String postId,
    required String uid,
  }) async {
    final postReference = _posts.doc(postId);
    final likeReference = postReference.collection('likes').doc(uid);

    await _firestore.runTransaction((transaction) async {
      final likeSnapshot = await transaction.get(likeReference);
      final postSnapshot = await transaction.get(postReference);

      if (!postSnapshot.exists || !likeSnapshot.exists) {
        return;
      }

      transaction.delete(likeReference);

      transaction.update(postReference, {
        'likeCount': FieldValue.increment(-1),
      });
    });
  }

  // Check whether a particular user liked a post.
  Future<bool> hasUserLikedPost({
    required String postId,
    required String uid,
  }) async {
    final document = await _posts
        .doc(postId)
        .collection('likes')
        .doc(uid)
        .get();

    return document.exists;
  }

  // Add a comment to a post.
  Future<String> addComment({
    required String postId,
    required String uid,
    required String userName,
    required String comment,
  }) async {
    final postReference = _posts.doc(postId);
    final commentReference = postReference.collection('comments').doc();

    final batch = _firestore.batch();

    batch.set(commentReference, {
      'id': commentReference.id,
      'userId': uid,
      'userName': userName,
      'comment': comment,
      'createdAt': FieldValue.serverTimestamp(),
    });

    batch.update(postReference, {
      'commentCount': FieldValue.increment(1),
    });

    await batch.commit();

    return commentReference.id;
  }

  // Get comments for a post, oldest first.
  Stream<List<Map<String, dynamic>>> getComments(String postId) {
    return _posts
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((document) {
        return {
          'id': document.id,
          ...document.data(),
        };
      }).toList();
    });
  }
}
