
import {setGlobalOptions} from "firebase-functions";
import {onCall, HttpsError} from "firebase-functions/v2/https";
import {getFirestore, FieldValue} from "firebase-admin/firestore";
import {initializeApp} from "firebase-admin/app";

initializeApp();

setGlobalOptions({maxInstances: 10});

const db = getFirestore();

/**
 * Like a post.
 * The like document ID is the authenticated user's UID,
 * preventing duplicate likes from the same user.
 */
export const likePost = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "You must be signed in.");
  }

  const postId = request.data?.postId;

  if (typeof postId !== "string" || !postId.trim()) {
    throw new HttpsError("invalid-argument", "A valid post ID is required.");
  }

  const uid = request.auth.uid;
  const postRef = db.collection("posts").doc(postId);
  const likeRef = postRef.collection("likes").doc(uid);

  await db.runTransaction(async (transaction) => {
    const postSnapshot = await transaction.get(postRef);

    if (!postSnapshot.exists) {
      throw new HttpsError("not-found", "Post not found.");
    }

    const likeSnapshot = await transaction.get(likeRef);

    if (!likeSnapshot.exists) {
      transaction.set(likeRef, {
        userId: uid,
        createdAt: FieldValue.serverTimestamp(),
      });

      transaction.update(postRef, {
        likeCount: FieldValue.increment(1),
      });
    }
  });

  return {success: true, liked: true};
});

/**
 * Unlike a post.
 * The counter is decremented only when the like document exists.
 */
export const unlikePost = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "You must be signed in.");
  }

  const postId = request.data?.postId;

  if (typeof postId !== "string" || !postId.trim()) {
    throw new HttpsError("invalid-argument", "A valid post ID is required.");
  }

  const uid = request.auth.uid;
  const postRef = db.collection("posts").doc(postId);
  const likeRef = postRef.collection("likes").doc(uid);

  await db.runTransaction(async (transaction) => {
    const postSnapshot = await transaction.get(postRef);

    if (!postSnapshot.exists) {
      throw new HttpsError("not-found", "Post not found.");
    }

    const likeSnapshot = await transaction.get(likeRef);

    if (likeSnapshot.exists) {
      transaction.delete(likeRef);

      transaction.update(postRef, {
        likeCount: FieldValue.increment(-1),
      });
    }
  });

  return {success: true, liked: false};
});

/**
 * Add a comment to a post.
 * The user ID comes from authentication, and the display name
 * is read from the user's public profile rather than trusted
 * from the client.
 */
export const addPostComment = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError("unauthenticated", "You must be signed in.");
  }

  const postId = request.data?.postId;
  const comment = request.data?.comment;

  if (typeof postId !== "string" || !postId.trim()) {
    throw new HttpsError("invalid-argument", "A valid post ID is required.");
  }

  if (
    typeof comment !== "string" ||
    !comment.trim() ||
    comment.trim().length > 2000
  ) {
    throw new HttpsError(
      "invalid-argument",
      "Comment must contain between 1 and 2000 characters.",
    );
  }

  const uid = request.auth.uid;
  const postRef = db.collection("posts").doc(postId);
  const profileRef = db.collection("publicProfiles").doc(uid);
  const commentRef = postRef.collection("comments").doc();

  await db.runTransaction(async (transaction) => {
    const postSnapshot = await transaction.get(postRef);
    const profileSnapshot = await transaction.get(profileRef);

    if (!postSnapshot.exists) {
      throw new HttpsError("not-found", "Post not found.");
    }

    if (!profileSnapshot.exists) {
      throw new HttpsError("failed-precondition", "User profile not found.");
    }

    const userName = profileSnapshot.data()?.fullName;

    if (typeof userName !== "string" || !userName.trim()) {
      throw new HttpsError(
        "failed-precondition",
        "Your profile must have a name before commenting.",
      );
    }

    transaction.set(commentRef, {
      id: commentRef.id,
      userId: uid,
      userName: userName.trim(),
      comment: comment.trim(),
      createdAt: FieldValue.serverTimestamp(),
    });

    transaction.update(postRef, {
      commentCount: FieldValue.increment(1),
    });
  });

  return {
    success: true,
    commentId: commentRef.id,
  };
});
